import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: calendar
    required property RiceTheme theme
    required property string face
    required property bool motionEnabled
    property date selected: new Date()
    property var events: []
    property var draft: null
    property bool removing: false
    property string error: ""
    readonly property string day: Qt.formatDate(selected, "yyyy-MM-dd")
    readonly property var agenda: events.filter(e => e.day === day)
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-calendar"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    BackgroundEffect.blurRegion: Region { item: panel; radius: panel.radius }
    visible: false
    color: "transparent"

    function open(date) {
        if (!visible) {
            selected = date;
            draft = null;
            visible = true;
            load({});
        }
        panel.forceActiveFocus();
    }
    function load(data) {
        if (store.running) return;
        error = "";
        store.environment = ({ RICE_EVENT: JSON.stringify(data) });
        store.running = true;
    }
    function edit(event) {
        draft = event;
        removing = false;
        error = "";
        title.text = event.title || "";
        notes.text = event.notes || "";
        allDay.checked = event.start === "";
        start.text = event.start || "09:00";
        end.text = event.end || "10:00";
        title.forceActiveFocus();
    }
    function back() {
        if (removing) removing = false;
        else if (draft) { draft = null; error = ""; }
        else visible = false;
    }

    IpcHandler {
        target: "calendar"
        function open(): void { calendar.open(new Date()); }
    }
    Process {
        id: store
        command: ["python3", Quickshell.shellPath("calendar-events.py")]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    if (result.error) { calendar.error = result.error; return; }
                    calendar.events = result.events;
                    calendar.removing = false;
                    calendar.draft = null;
                } catch (e) { calendar.error = "Couldn’t read calendar events."; }
            }
        }
    }

    component Caption: Text {
        font { family: calendar.face; pixelSize: 13 }
        color: calendar.theme.ink
        textFormat: Text.PlainText
    }
    component Action: Button {
        id: button
        property bool primary: false
        implicitHeight: 34
        horizontalPadding: 12
        hoverEnabled: true
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        background: Rectangle {
            radius: calendar.theme.rowRadius
            color: button.primary ? calendar.theme.ink : button.hovered || button.visualFocus ? calendar.theme.hover : calendar.theme.tile
            opacity: button.enabled ? 1 : 0.45
        }
        contentItem: Caption {
            text: button.text
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: button.primary ? calendar.theme.inverseInk : calendar.theme.ink
        }
    }
    component Field: TextField {
        id: field
        Layout.fillWidth: true
        implicitHeight: 38
        leftPadding: 11
        rightPadding: 11
        color: calendar.theme.ink
        placeholderTextColor: calendar.theme.muted
        font { family: calendar.face; pixelSize: 14 }
        background: Rectangle {
            radius: calendar.theme.rowRadius
            color: calendar.theme.tile
            border.color: field.activeFocus ? calendar.theme.muted : calendar.theme.line
        }
    }

    MouseArea { anchors.fill: parent; onClicked: if (!calendar.draft) calendar.visible = false }
    RiceMenuSurface {
        id: panel
        anchors.centerIn: parent
        width: Math.min(parent.width - 36, 768)
        height: Math.min(parent.height - 40, 434)
        radius: calendar.theme.radiusPanel
        color: calendar.theme.surface
        border.color: calendar.theme.line
        motionEnabled: calendar.motionEnabled
        revealOrigin: Item.Center
        Keys.onEscapePressed: calendar.back()
        MouseArea { anchors.fill: parent }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 12
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 10
                spacing: 8
                RowLayout {
                    Caption {
                        Layout.fillWidth: true
                        text: Qt.formatDate(calendar.selected, "MMMM yyyy")
                        font.pixelSize: 19
                        font.weight: Font.Medium
                    }
                    Action { text: "‹"; Accessible.name: "Previous month"; onClicked: calendar.selected = new Date(grid.year, grid.month - 1, 1) }
                    Action { text: "Today"; onClicked: calendar.selected = new Date() }
                    Action { text: "›"; Accessible.name: "Next month"; onClicked: calendar.selected = new Date(grid.year, grid.month + 1, 1) }
                }
                DayOfWeekRow {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 26
                    spacing: 0
                    delegate: Caption {
                        required property var model
                        text: model.shortName
                        color: calendar.theme.muted
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
                MonthGrid {
                    id: grid
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0
                    month: calendar.selected.getMonth()
                    year: calendar.selected.getFullYear()
                    delegate: Item {
                        id: cell
                        required property var model
                        readonly property string key: Qt.formatDate(model.date, "yyyy-MM-dd")
                        readonly property bool chosen: key === calendar.day
                        HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.min(parent.width - 3, parent.height - 3, 44)
                            height: width
                            radius: 14
                            color: cell.chosen ? calendar.theme.ink : over.hovered ? calendar.theme.hover : "transparent"
                            border.color: cell.model.today ? calendar.theme.muted : "transparent"
                            Caption {
                                anchors.centerIn: parent
                                text: cell.model.day
                                font.pixelSize: 14
                                color: cell.chosen ? calendar.theme.inverseInk : calendar.theme.ink
                                opacity: cell.model.month === grid.month ? 1 : 0.4
                            }
                            Rectangle {
                                visible: calendar.events.some(event => event.day === cell.key)
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 5
                                width: 4; height: 4; radius: 2
                                color: cell.chosen ? calendar.theme.inverseInk : calendar.theme.secondary
                            }
                        }
                    }
                    onClicked: date => calendar.selected = date
                }
            }
            Rectangle {
                Layout.preferredWidth: 290
                Layout.fillHeight: true
                radius: calendar.theme.radiusCard
                color: calendar.theme.tile
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 10
                    RowLayout {
                        Caption {
                            Layout.fillWidth: true
                            text: Qt.formatDate(calendar.selected, "dddd, MMM d")
                            font { pixelSize: 16; weight: Font.Medium }
                        }
                        Action { text: "×"; Accessible.name: "Close"; onClicked: calendar.back() }
                    }
                    RiceListView {
                        visible: !calendar.draft
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        model: calendar.agenda
                        spacing: 5
                        delegate: Button {
                            id: eventButton
                            required property var modelData
                            width: ListView.view.width
                            height: 58
                            enabled: !!modelData.id
                            hoverEnabled: true
                            onClicked: calendar.edit(modelData)
                            background: Rectangle {
                                radius: 9
                                color: eventButton.hovered || eventButton.visualFocus ? calendar.theme.hover : calendar.theme.tile
                            }
                            contentItem: Column {
                                spacing: 3
                                Caption { width: parent.width; text: eventButton.modelData.title; elide: Text.ElideRight; font.weight: Font.Medium }
                                Caption { text: eventButton.modelData.start ? eventButton.modelData.start + " – " + eventButton.modelData.end : "All day"; color: calendar.theme.muted }
                            }
                        }
                        Caption { anchors.centerIn: parent; visible: !calendar.agenda.length; text: "No events"; color: calendar.theme.muted }
                    }
                    ColumnLayout {
                        visible: !!calendar.draft
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 10
                        Field { id: title; placeholderText: "Event title" }
                        Field { id: notes; placeholderText: "Notes" }
                        Action { id: allDay; checkable: true; text: checked ? "All day  ✓" : "All day"; primary: checked }
                        RowLayout {
                            visible: !allDay.checked
                            Field { id: start; placeholderText: "09:00"; Accessible.name: "Start time" }
                            Caption { text: "–" }
                            Field { id: end; placeholderText: "10:00"; Accessible.name: "End time" }
                        }
                        Item { Layout.fillHeight: true }
                        Action {
                            visible: !!calendar.draft?.id
                            text: calendar.removing ? "Confirm delete" : "Delete event"
                            onClicked: {
                                if (calendar.removing) calendar.load({id: calendar.draft.id, remove: true});
                                else calendar.removing = true;
                            }
                        }
                    }
                    Caption { visible: !!text; text: calendar.error; color: calendar.theme.error; Layout.fillWidth: true; wrapMode: Text.Wrap }
                    RowLayout {
                        Action { visible: !!calendar.draft; text: "Cancel"; onClicked: calendar.back() }
                        Action {
                            Layout.fillWidth: true
                            primary: true
                            text: calendar.draft ? "Save" : "New event"
                            enabled: !store.running && (!calendar.draft || !!title.text.trim())
                            onClicked: {
                                if (!calendar.draft) calendar.edit({});
                                else calendar.load({id: calendar.draft.id || "", title: title.text.trim(), notes: notes.text,
                                    day: calendar.day, start: allDay.checked ? "" : start.text, end: allDay.checked ? "" : end.text});
                            }
                        }
                    }
                }
            }
        }
    }
}
