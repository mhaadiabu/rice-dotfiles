import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications

Scope {
    id: center

    required property var bar
    required property var trigger
    required property date today
    required property string face
    required property RiceTheme theme
    readonly property Item menuItem: popup
    required property Item host
    required property bool motionEnabled
    required property bool shown
    signal closeRequested()
    signal openCalendar(date day)
    property bool dnd: false
    onDndChanged: {
        if (!dnd) return;
        bannerTimer.stop();
        if (bannerNotice?.transient) bannerNotice.expire();
        bannerNotice = null;
    }
    property Notification bannerNotice
    property var agenda: []

    Process {
        id: readAgenda
        command: ["python3", Quickshell.shellPath("calendar-events.py")]
        stdout: StdioCollector {
            onStreamFinished: {
                const end = new Date(center.today);
                end.setDate(end.getDate() + 7);
                const first = Qt.formatDate(center.today, "yyyy-MM-dd");
                const last = Qt.formatDate(end, "yyyy-MM-dd");
                try {
                    center.agenda = JSON.parse(text).events.filter(e => e.day >= first && e.day < last)
                        .slice(0, 2).map(e => [e.day === first ? "Today" : Qt.formatDate(new Date(e.day + "T12:00:00"), "ddd"),
                            e.start || "All day", e.title].join("   "));
                } catch (error) { center.agenda = []; }
            }
        }
    }

    function clearAll() {
        const notices = Array.from(server.trackedNotifications.values);
        for (const notice of notices) {
            if (!notice.transient) notice.dismiss();
        }
    }

    // Notifications sometimes carry HTML even when the server advertises plain text.
    function readableText(value) {
        const entities = { amp: "&", lt: "<", gt: ">", quot: '"', apos: "'", nbsp: " " };
        return (value || "")
            .replace(/<br\s*\/?\s*>|<\/p\s*>/gi, "\n")
            .replace(/<\/?(?:a|b|strong|i|em|u|p|span|img)\b[^>]*>/gi, "")
            .replace(/&(amp|lt|gt|quot|apos|nbsp|#\d+|#x[0-9a-f]+);/gi, (match, entity) => {
                const key = entity.toLowerCase();
                if (!key.startsWith("#")) return entities[key];
                const number = key.startsWith("#x") ? parseInt(key.substring(2), 16) : parseInt(key.substring(1), 10);
                return number > 0 && number <= 0x10ffff ? String.fromCodePoint(number) : match;
            })
            .trim();
    }

    function iconSource(notice) {
        if (!notice) return "";
        const app = DesktopEntries.heuristicLookup(notice.desktopEntry || notice.appName);
        for (const icon of [app?.icon, notice.appIcon]) {
            if (!icon) continue;
            if (icon.startsWith("/")) return "file://" + icon;
            if (icon.startsWith("file://")) return icon;
            const themed = Quickshell.iconPath(icon, true);
            if (themed) return themed;
        }
        return "";
    }

    function originHost(value) {
        const match = value.trim().match(/^(?:https?:\/\/)?((?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z0-9-]+)(?::\d+)?\/?$/i);
        return match ? match[1].toLowerCase() : "";
    }

    function presentation(notice) {
        const appName = notice?.appName || "Notification";
        const message = readableText(notice?.body);
        const originHint = notice?.hints?.["x-kde-origin-name"];
        const origin = typeof originHint === "string" ? readableText(originHint) : "";
        const browser = /ardia|chrom(e|ium)|firefox|brave|vivaldi|helium|microsoft-edge|epiphany|\bzen\b|opera/i
            .test(appName + " " + (notice?.desktopEntry || ""));
        const firstLine = message.split("\n", 1)[0];
        // A URL sent as the entire message is content, not a source label.
        const bodyHost = browser && message.includes("\n") ? originHost(firstLine) : "";
        const host = originHost(origin) || (origin ? "" : bodyHost);
        const site = host || origin;
        const whatsapp = host === "web.whatsapp.com" || host === "whatsapp.com";
        const image = notice?.image || "";
        const localImage = /^(?:file:\/\/|image:\/\/)/.test(image) ? image : "";
        const label = whatsapp ? "WhatsApp" : site || appName;
        const duplicate = (bodyHost && bodyHost === host) || (origin && firstLine === origin);
        const body = duplicate && message.includes("\n") ? message.slice(firstLine.length).trim() : message;
        const summary = readableText(notice?.summary);
        return {
            name: label,
            via: site && label !== appName ? appName : "",
            summary,
            message: body === summary ? "" : body,
            icon: whatsapp ? Quickshell.shellPath("icons/sites/whatsapp.ico")
                : site ? localImage || iconSource(notice) : iconSource(notice) || localImage
        };
    }

    // Keep arrival times across panel opens without inventing times for restored notices.
    property var received: ({})
    function timestamp(id) {
        const date = received[id];
        if (!date) return "";
        if (date.toDateString() !== today.toDateString()) return Qt.formatDate(date, "MMM d");
        const minutes = Math.floor((today - date) / 60000);
        return minutes < 1 ? "now" : minutes < 60 ? minutes + "m" : Qt.formatTime(date, "HH:mm");
    }

    function updateTimer() {
        bannerTimer.stop();
        if (!bannerNotice || banner.interacting) return;
        bannerTimer.interval = bannerNotice.expireTimeout > 0 ? Math.max(3000, bannerNotice.expireTimeout)
            : bannerNotice.urgency === NotificationUrgency.Critical ? 12000 : 5500;
        bannerTimer.start();
    }

    Connections {
        target: center.bannerNotice
        function onClosed() {
            bannerTimer.stop();
            center.bannerNotice = null;
        }
    }

    // Niri and the file monitor can report the same screenshot in either order.
    property double lastCapture: 0
    function isCaptureMessage(notice) {
        return notice?.summary === "Screenshot captured"
            && notice.body.includes("paste the image from the clipboard");
    }
    function captureSaved() {
        lastCapture = Date.now();
        if (isCaptureMessage(bannerNotice)) bannerNotice.expire();
    }

    NotificationServer {
        id: server
        actionsSupported: true
        persistenceSupported: true
        imageSupported: true
        extraHints: ["x-kde-origin-name"]
        onNotification: notice => {
            notice.tracked = true;
            if (notice.lastGeneration) return;
            if (isCaptureMessage(notice) && Date.now() - center.lastCapture < 1000) {
                notice.expire();
                return;
            }
            const id = notice.id;
            if (!(id in center.received))
                notice.closed.connect(() => { delete center.received[id]; });
            center.received[id] = new Date();
            center.receivedChanged();
            if (center.shown || center.dnd) {
                if (notice.transient) notice.expire();
                return;
            }
            // Don't swap the target under a pointer about to invoke an action.
            if (center.bannerNotice && banner.interacting && center.bannerNotice !== notice && !notice.transient)
                return;
            if (center.bannerNotice?.transient && center.bannerNotice !== notice)
                center.bannerNotice.expire();
            center.bannerNotice = notice;
            center.updateTimer();
        }
    }

    Timer {
        id: bannerTimer
        onTriggered: {
            if (center.bannerNotice?.transient) center.bannerNotice.expire();
            center.bannerNotice = null;
        }
    }

    component SmallButton: Button {
        id: control
        font.family: center.face
        font.pixelSize: 13
        flat: true
        hoverEnabled: true
        leftPadding: 8
        rightPadding: 8
        topPadding: 4
        bottomPadding: 4
        palette.buttonText: center.theme.secondary
        background: Rectangle {
            radius: center.theme.rowRadius
            color: control.hovered || control.visualFocus || control.down ? center.theme.hover : "transparent"
        }
    }

    component NoticeCard: Item {
        id: card
        readonly property Item surface: cardSurface
        property var capture: null
        property bool floating: false
        property bool tucked: false
        signal captureDismissed()
        required property Notification notice
        property bool expanded: false
        readonly property bool canExpand: !capture && (sourceText.truncated || titleText.truncated || bodyText.truncated || actions.some(action => action.identifier !== "default"))
        readonly property var actions: capture
            ? [{identifier: "default"}, {identifier: "folder", text: "Show in folder"}]
            : Array.from(notice?.actions ?? [])
        readonly property var primaryAction: actions.find(action => action.identifier === "default")

        function activate(action) {
            if (capture) {
                Quickshell.execDetached(action.identifier === "default"
                    ? ["xdg-open", capture.path] : ["dolphin", "--select", capture.path]);
                dismiss();
                return;
            }
            if (center.shown) center.closeRequested();
            if (center.bannerNotice === notice) center.bannerNotice = null;
            action.invoke();
        }
        readonly property var display: capture ? {
            name: capture.video ? "Screen recording" : "Screenshot",
            summary: capture.name, message: "", icon: capture.video ? "" : capture.uri
        } : center.presentation(notice)
        readonly property string appName: display.name
        readonly property string summary: display.summary
        readonly property string message: display.message
        implicitHeight: Math.max(52, content.implicitHeight + 20)
        property real swipeX: 0
        property real dragStartX: 0
        property bool dismissing: false
        readonly property bool interacting: hover.hovered || drag.active || wheelEnd.running || settle.running
        readonly property real dismissDistance: Math.min(104, width * 0.28)

        function dismiss() {
            if (capture) {
                captureDismissed();
                return;
            }
            const closing = notice;
            if (closing && center.bannerNotice === closing) {
                bannerTimer.stop();
                center.bannerNotice = null;
            }
            closing?.dismiss();
        }

        function finishSwipe() {
            dismissing = Math.abs(swipeX) >= dismissDistance && swipeX !== 0;
            if (!center.motionEnabled) {
                swipeX = 0;
                if (dismissing) dismiss();
                return;
            }
            settle.to = dismissing ? Math.sign(swipeX) * (width + 16) : 0;
            settle.restart();
        }

        HoverHandler { id: hover }

        onNoticeChanged: {
            expanded = false;
            wheelEnd.stop();
            settle.stop();
            swipeX = 0;
            dismissing = false;
        }

        NumberAnimation {
            id: settle
            target: card
            property: "swipeX"
            duration: 145
            easing.type: Easing.OutCubic
            onFinished: if (card.dismissing) card.dismiss()
        }

        Timer {
            id: wheelEnd
            interval: 110
            onTriggered: card.finishSwipe()
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            scrollGestureEnabled: true

            onWheel: event => {
                const delta = event.pixelDelta;
                event.accepted = Boolean(card.notice || card.capture) && Math.abs(delta.x) > Math.abs(delta.y);
                if (!event.accepted || card.dismissing) return;
                settle.stop();
                card.swipeX = Math.max(-card.width, Math.min(card.width, card.swipeX + delta.x * 2.5));
                wheelEnd.restart();
            }
        }

        DragHandler {
            id: drag
            target: null
            yAxis.enabled: false
            enabled: Boolean(card.notice || card.capture) && !card.dismissing
            onActiveChanged: {
                if (active) {
                    wheelEnd.stop();
                    settle.stop();
                    card.dragStartX = card.swipeX;
                } else {
                    card.finishSwipe();
                }
            }
            onActiveTranslationChanged: {
                if (active) card.swipeX = card.dragStartX + activeTranslation.x;
            }
        }

        Rectangle {
            anchors.fill: parent
            id: cardSurface
            color: card.floating ? center.theme.surface : center.theme.card
            radius: card.floating ? center.theme.menuRadius : center.theme.radiusCard
            border.color: cardTarget.activeFocus ? center.theme.accent : center.theme.line

            MouseArea {
                id: cardTarget
                anchors.fill: parent
                enabled: !!card.primaryAction || card.canExpand || card.expanded
                activeFocusOnTab: enabled
                Accessible.role: Accessible.Button
                Accessible.name: (card.primaryAction ? "Open " : card.expanded ? "Collapse " : "Expand ") + (card.summary || card.appName)
                Accessible.onPressAction: activateCard()
                Keys.onReturnPressed: activateCard()
                Keys.onSpacePressed: activateCard()
                cursorShape: Qt.PointingHandCursor
                onClicked: activateCard()
                function activateCard() {
                    if (card.primaryAction) card.activate(card.primaryAction);
                    else card.expanded = !card.expanded;
                }
            }
            opacity: 1 - Math.min(0.65, Math.abs(card.swipeX) / Math.max(1, width))
            transform: Translate { x: card.swipeX }

            Rectangle {
                id: iconFrame
                opacity: card.tucked ? 0 : 1
                x: 12
                y: 12
                width: card.capture ? 60 : 32
                height: card.capture ? 46 : 32
                radius: center.theme.rowRadius
                color: card.capture ? center.theme.tile
                    : appIcon.status === Image.Ready ? "transparent" : center.theme.selected

                Image {
                    id: appIcon
                    anchors.fill: parent
                    anchors.margins: card.capture ? 4 : 0
                    source: card.display.icon
                    asynchronous: !!card.capture
                    sourceSize: Qt.size(2 * parent.width, 2 * parent.height)
                    fillMode: Image.PreserveAspectFit
                }

                RiceBarGlyph {
                    visible: !!card.capture && appIcon.status !== Image.Ready
                    anchors.centerIn: parent
                    glyph: card.capture?.video ? "record" : "wallpaper"
                    ink: center.theme.secondary
                }

                Text {
                    anchors.centerIn: parent
                    visible: !card.capture && appIcon.status !== Image.Ready
                    text: card.appName.charAt(0).toUpperCase()
                    color: center.theme.ink
                    font.family: center.face
                    font.pixelSize: 14
                    font.weight: Font.Medium
                }
            }

            ColumnLayout {
                id: content
                opacity: card.tucked ? 0 : 1
                x: iconFrame.x + iconFrame.width + 10
                y: 10
                width: parent.width - x - 10
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        Layout.fillWidth: true
                        id: sourceText
                        wrapMode: card.expanded ? Text.WrapAtWordBoundaryOrAnywhere : Text.NoWrap
                        maximumLineCount: card.expanded ? 2147483647 : 1
                        text: card.appName + (card.display.via ? "  ·  " + card.display.via : "")
                        textFormat: Text.PlainText
                        elide: card.expanded ? Text.ElideNone : Text.ElideMiddle
                        color: center.theme.muted
                        font.family: center.face
                        font.pixelSize: 12
                    }

                    Text {
                        visible: text.length > 0
                        text: center.timestamp(card.notice?.id)
                        color: center.theme.muted
                        font { family: center.face; pixelSize: 11 }
                    }

                    SmallButton {
                        visible: card.expanded || card.canExpand
                        text: card.expanded ? "Less" : "More"
                        font.pixelSize: 12
                        topPadding: 2
                        bottomPadding: 2
                        onClicked: card.expanded = !card.expanded
                    }

                    SmallButton {
                        Layout.preferredWidth: 23
                        Layout.preferredHeight: 20
                        text: "×"
                        leftPadding: 0
                        rightPadding: 0
                        topPadding: 0
                        bottomPadding: 0
                        Accessible.name: "Dismiss notification"
                        onClicked: card.dismiss()
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    id: titleText
                    text: card.summary
                    textFormat: Text.PlainText
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    maximumLineCount: card.expanded ? 2147483647 : card.capture ? 1 : 2
                    elide: card.capture ? Text.ElideMiddle : Text.ElideRight
                    color: center.theme.ink
                    font.family: center.face
                    font.pixelSize: 14
                    font.weight: Font.Medium
                }

                Text {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    id: bodyText
                    text: card.message
                    textFormat: Text.PlainText
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    maximumLineCount: card.expanded ? 2147483647 : 3
                    elide: Text.ElideRight
                    color: center.theme.secondary
                    font.family: center.face
                    font.pixelSize: 13
                }

                Flow {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    visible: (card.expanded || !!card.capture) && card.actions.length > 0
                    spacing: 6

                    Repeater {
                        model: card.actions
                        SmallButton {
                            id: action
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            leftPadding: 12
                            rightPadding: 12
                            topPadding: 5
                            bottomPadding: 5
                            required property var modelData
                            readonly property bool primary: modelData.identifier === "default"
                            text: primary ? "Open" : center.readableText(modelData.text) || "Open"
                            width: Math.min(implicitWidth, parent.width)
                            onClicked: card.activate(modelData)

                            contentItem: Text {
                                text: action.text
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: action.primary ? center.theme.ink : center.theme.secondary
                                font: action.font
                                horizontalAlignment: Text.AlignHCenter
                            }

                            background: Rectangle {
                                radius: center.theme.rowRadius
                                color: action.hovered || action.visualFocus || action.down ? center.theme.selected
                                    : action.primary ? center.theme.hover : "transparent"
                                border.color: action.primary ? "transparent" : center.theme.line
                            }
                        }
                    }
                }
            }
        }
    }

    FocusScope {
        id: popup
        parent: center.host
        visible: center.shown
        x: Math.round(center.trigger.x + (center.trigger.width - width) / 2)
        y: center.theme.popoverTop
        width: Math.min(368, parent.width - 2 * center.theme.popoverSide)
        height: Math.min(parent.height - 16, 544, stack.implicitHeight + 2 * center.theme.panelPadding)

        onVisibleChanged: {
            if (!visible) return;
            if (center.bannerNotice?.transient) center.bannerNotice.expire();
            center.bannerNotice = null;
            forceActiveFocus();
            readAgenda.running = true;
        }

        MouseArea { anchors.fill: parent }

        RiceMenuSurface {
            anchors.fill: parent
            color: center.theme.surface
            radius: center.theme.radiusPanel
            border.color: center.theme.line
            revealOrigin: Item.Top
            motionEnabled: center.motionEnabled

            ColumnLayout {
                id: stack
                anchors.fill: parent
                anchors.margins: center.theme.panelPadding
                spacing: center.theme.gap

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: "Notifications"
                        color: center.theme.ink
                        font.family: center.face
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                    }
                    SmallButton {
                        text: "Clear all"
                        visible: notices.count > 0
                        onClicked: center.clearAll()
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: notices.count ? cards.implicitHeight : 68
                    Layout.minimumHeight: 0
                    clip: true
                    Flickable {
                        id: feed
                        anchors.fill: parent
                        anchors.rightMargin: contentHeight > height ? 7 : 0
                        clip: true
                        contentWidth: width
                        contentHeight: cards.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds
                        flickableDirection: Flickable.VerticalFlick
                        acceptedButtons: Qt.NoButton

                        RiceTrackpadScroll { viewport: feed }

                        Column {
                            id: cards
                            width: feed.width
                            spacing: 8

                            Repeater {
                                id: notices
                                model: ScriptModel {
                                    values: Array.from(server.trackedNotifications.values).reverse()
                                        .filter(notice => !notice.transient)
                                }
                                delegate: NoticeCard {
                                    required property Notification modelData
                                    width: cards.width
                                    height: implicitHeight
                                    notice: modelData
                                }
                            }
                        }

                        ScrollBar.vertical: ScrollBar {
                            parent: feed.parent
                            x: feed.width + 2
                            height: feed.height
                            width: 5
                            palette.mid: center.theme.outline
                            palette.dark: center.theme.ink
                            policy: ScrollBar.AsNeeded
                            minimumSize: 0.07
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: notices.count === 0
                        text: "No notifications"
                        color: center.theme.muted
                        font.family: center.face
                        font.pixelSize: 14
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: calendarColumn.implicitHeight + 24
                    radius: center.theme.radiusCard
                    color: center.theme.tile

                    ColumnLayout {
                        id: calendarColumn
                        anchors { fill: parent; margins: 12 }
                        spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: Qt.formatDateTime(center.today, "MMMM yyyy")
                            color: center.theme.ink
                            font.family: center.face
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                        }
                        SmallButton {
                            text: "Open Calendar"
                            onClicked: {
                                center.openCalendar(center.today);
                            }
                        }
                    }

                    DayOfWeekRow {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 19
                        spacing: 0
                        delegate: Text {
                            required property var model
                            text: model.shortName
                            horizontalAlignment: Text.AlignHCenter
                            color: center.theme.muted
                            font.family: center.face
                            font.pixelSize: 11
                        }
                    }

                    MonthGrid {
                        id: calendar
                        onClicked: date => center.openCalendar(date)
                        Layout.fillWidth: true
                        Layout.preferredHeight: 150
                        month: center.today.getMonth()
                        year: center.today.getFullYear()
                        spacing: 0
                        delegate: Item {
                            id: cell
                            required property var model
                            readonly property bool today: model.today
                            Rectangle {
                                anchors.centerIn: parent
                                width: 24
                                height: 24
                                radius: 12
                                visible: cell.today
                                color: center.theme.accent
                            }
                            Text {
                                anchors.centerIn: parent
                                opacity: cell.today || cell.model.month === calendar.month ? 1 : 0.68
                                text: cell.model.day
                                color: cell.today ? "white" : cell.model.month === calendar.month ? center.theme.ink : center.theme.muted
                                font.family: center.face
                                font.pixelSize: 12
                            }
                        }
                    }
                    Repeater {
                        model: center.agenda
                        Text {
                            required property string modelData
                            Layout.fillWidth: true
                            text: modelData
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: center.theme.secondary
                            font.family: center.face
                            font.pixelSize: 12
                        }
                    }
                    }
                }
            }
        }
    }

    RiceCaptures {
        id: deck
        theme: center.theme
        screen: center.bar.screen
        implicitWidth: bannerWindow.implicitWidth
        bannerOffset: bannerWindow.visible ? bannerWindow.height + 8 : 0
        quiet: center.dnd || center.shown
        onScreenshotSaved: center.captureSaved()

        cardDelegate: NoticeCard {
            id: preview
            required property int index
            required property string name
            required property string path
            required property string uri
            required property bool video
            notice: null
            capture: ({ name, path, uri, video })
            floating: true
            tucked: index > 0 && !deck.expanded
            enabled: !tucked && !fade.running
            width: parent.width
            height: deck.cardHeight
            y: index * deck.step
            z: -index
            scale: tucked ? 1 - index * 0.045 : 1
            Behavior on y { enabled: center.motionEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on scale { enabled: center.motionEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Component.onCompleted: if (center.motionEnabled) enter.start()
            NumberAnimation {
                id: enter
                target: preview
                property: "opacity"
                from: 0; to: 1; duration: 150
            }
            onCaptureDismissed: {
                if (dismissing || !center.motionEnabled) deck.remove(index);
                else fade.start();
            }
            NumberAnimation {
                id: fade
                target: preview
                property: "opacity"
                to: 0; duration: 130
                onFinished: deck.remove(preview.index)
            }
            Timer {
                interval: 7000
                running: !deck.expanded && !preview.interacting
                onTriggered: preview.dismiss()
            }
        }
    }

    PanelWindow {
        id: bannerWindow
        BackgroundEffect.blurRegion: Region {
            x: Math.round(banner.swipeX)
            width: bannerScroll.width
            height: bannerScroll.height
            radius: center.theme.menuRadius
        }
        anchors { top: true; right: true }
        margins { top: center.theme.popoverTop; right: center.theme.popoverSide }
        exclusiveZone: 0
        implicitWidth: 354
        implicitHeight: Math.min(banner.implicitHeight, screen.height * 0.55)
        screen: center.bar.screen
        visible: center.bannerNotice !== null && !center.shown
        color: "transparent"

        Flickable {
            id: bannerScroll
            anchors.fill: parent
            clip: true
            contentWidth: width
            contentHeight: banner.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            acceptedButtons: Qt.NoButton
            onContentHeightChanged: if (!banner.expanded) contentY = 0
            RiceTrackpadScroll { viewport: bannerScroll }

            NoticeCard {
                id: banner
                width: parent.width
                height: implicitHeight
                floating: true
                notice: center.bannerNotice
                onInteractingChanged: center.updateTimer()
            }
        }
    }
}
