import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: deck
    required property string face
    required property RiceTheme theme
    required property bool motionEnabled
    required property bool quiet
    signal screenshotSaved()
    readonly property int cardHeight: 74
    readonly property int step: hover.hovered ? cardHeight + 7 : 8
    anchors { bottom: true }
    margins.bottom: 22
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "rice-captures"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"
    visible: captures.count > 0
    implicitWidth: Math.min(screen.width - 32, 458)
    implicitHeight: 3 * (cardHeight + 7)
    mask: Region { item: stack; radius: 19 }
    BackgroundEffect.blurRegion: Region { item: stack; radius: 19 }
    onQuietChanged: if (quiet) captures.clear()

    ListModel { id: captures }
    Process {
        id: watcher
        command: ["python3", Quickshell.shellPath("capture-watch.py")]
        running: true
        stdout: SplitParser {
            onRead: line => {
                if (deck.quiet) return;
                const capture = JSON.parse(line);
                if (!capture.video) deck.screenshotSaved();
                for (let i = captures.count - 1; i >= 0; --i)
                    if (captures.get(i).path === capture.path) captures.remove(i);
                captures.insert(0, capture);
                if (captures.count > 3) captures.remove(3);
            }
        }
    }

    component Action: Button {
        id: button
        hoverEnabled: true
        horizontalPadding: 11
        implicitHeight: 30
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        background: Rectangle {
            radius: 15
            color: button.hovered ? deck.theme.selected : deck.theme.hover
            border.color: deck.theme.line
        }
        contentItem: Text {
            text: button.text
            color: deck.theme.ink
            font { family: deck.face; pixelSize: 12; weight: Font.Medium }
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
        }
    }

    Item {
        id: stack
        anchors.bottom: parent.bottom
        width: parent.width
        height: deck.cardHeight + Math.max(0, captures.count - 1) * deck.step
        HoverHandler { id: hover; blocking: false }

        Repeater {
            model: captures
            delegate: Rectangle {
                id: card
                required property int index
                required property string name
                required property string path
                required property string uri
                required property bool video
                property bool leaving: false
                width: parent.width
                height: deck.cardHeight
                anchors.bottom: parent.bottom
                anchors.bottomMargin: index * deck.step
                z: -index
                radius: 19
                border.color: deck.theme.line
                color: deck.theme.surface
                border.width: 1
                scale: hover.hovered ? 1 : 1 - index * 0.045
                opacity: leaving ? 0 : 1
                transform: Translate { y: card.leaving ? 12 : 0; Behavior on y { NumberAnimation { duration: deck.motionEnabled ? 140 : 0 } } }
                Behavior on anchors.bottomMargin { enabled: deck.motionEnabled; NumberAnimation { duration: 210; easing.type: Easing.OutCubic } }
                Behavior on scale { enabled: deck.motionEnabled; NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
                Behavior on opacity { enabled: deck.motionEnabled; NumberAnimation { duration: 140 } }
                Component.onCompleted: if (deck.motionEnabled) enter.start()
                NumberAnimation {
                    id: enter
                    target: card
                    property: "opacity"
                    from: 0; to: 1; duration: 160
                }

                function dismiss() {
                    if (leaving) return;
                    leaving = true;
                    removeDelay.start();
                }
                function open() {
                    Quickshell.execDetached(["xdg-open", path]);
                    dismiss();
                }
                Timer {
                    interval: 7000
                    running: !hover.hovered && !card.leaving
                    onTriggered: card.dismiss()
                }
                Timer {
                    id: removeDelay
                    interval: deck.motionEnabled ? 150 : 1
                    onTriggered: if (card.index >= 0) captures.remove(card.index)
                }

                RowLayout {
                    visible: card.index === 0 || hover.hovered
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 10
                    Rectangle {
                        Layout.preferredWidth: 76
                        Layout.fillHeight: true
                        color: deck.theme.tile
                        radius: card.radius - 10
                        Image {
                            id: thumbnail
                            anchors.fill: parent
                            anchors.margins: 3
                            visible: !card.video
                            source: card.video ? "" : card.uri
                            asynchronous: true
                            sourceSize: Qt.size(152, 108)
                            fillMode: Image.PreserveAspectFit
                        }
                        RiceBarGlyph {
                            visible: card.video || thumbnail.status !== Image.Ready
                            anchors.centerIn: parent
                            glyph: card.video ? "record" : "wallpaper"
                            ink: deck.theme.secondary
                        }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: card.open() }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3
                        Text {
                            text: card.video ? "Screen recording" : "Screenshot"
                            color: deck.theme.ink
                            font { family: deck.face; pixelSize: 13; weight: Font.Medium }
                        }
                        Text {
                            Layout.fillWidth: true
                            text: card.name
                            textFormat: Text.PlainText
                            elide: Text.ElideMiddle
                            color: deck.theme.muted
                            font { family: deck.face; pixelSize: 12 }
                        }
                    }
                    Action { text: "Open"; onClicked: card.open() }
                    Action {
                        text: "Show in folder"
                        onClicked: {
                            Quickshell.execDetached(["dolphin", "--select", card.path]);
                            card.dismiss();
                        }
                    }
                }
                Action {
                    visible: hover.hovered
                    text: "×"
                    Accessible.name: "Dismiss"
                    onClicked: card.dismiss()
                    width: 24
                    height: 24
                    horizontalPadding: 0
                    background: Rectangle { radius: 12; color: deck.theme.card; border.color: deck.theme.line }
                }
            }
        }
    }
}
