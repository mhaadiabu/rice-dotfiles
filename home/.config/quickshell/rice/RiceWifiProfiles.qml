import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

ColumnLayout {
    id: profiles
    required property RiceTheme theme
    required property string face
    required property string device
    required property bool radioOn
    required property string security
    required property real strength
    property var info: ({})
    property string uuid: ""
    property bool saved: false
    property bool confirming: false
    property string feedback: ""
    readonly property var list: info.saved ?? []
    readonly property var profile: list.find(item => item.uuid === uuid)
    readonly property bool connected: !!uuid && info.uuid === uuid
    readonly property bool browsing: saved || !!uuid
    readonly property bool busy: action.running
    spacing: 1
    Layout.fillWidth: true
    visible: browsing

    function refresh() {
        if (reader.running) { reader.pending = true; return; }
        reader.command = ["python3", Quickshell.shellPath("wifi-info.py"), device];
        reader.running = true;
    }

    function back() {
        feedback = "";
        if (confirming) confirming = false;
        else if (uuid) uuid = "";
        else saved = false;
    }

    function reset() {
        saved = false;
        uuid = "";
        confirming = false;
        feedback = "";
        filter.clear();
    }

    function run(operation, args) {
        if (busy) return;
        feedback = "";
        action.operation = operation;
        action.command = ["nmcli", "-w", "15", ...args];
        action.running = true;
    }

    Process {
        id: reader
        property bool pending: false
        stdout: StdioCollector {
            onStreamFinished: {
                try { profiles.info = JSON.parse(text); }
                catch (error) { profiles.feedback = "Couldn’t read Wi-Fi settings."; }
            }
        }
        onExited: if (pending) { pending = false; Qt.callLater(profiles.refresh); }
    }

    Process {
        id: action
        property string operation
        onExited: code => {
            if (code !== 0) profiles.feedback = "Couldn’t " + operation + ". Try again.";
            else if (operation === "forget network" || operation === "disconnect" || operation === "connect")
                profiles.reset();
            profiles.refresh();
        }
    }

    RiceMenuLink {
        theme: profiles.theme
        face: profiles.face
        back: true
        text: profiles.profile?.name ?? (profiles.uuid ? "Network details" : "Saved networks")
        Accessible.name: "Back"
        onClicked: profiles.back()
    }
    RiceMenuDivider { theme: profiles.theme }
    TextField {
        id: filter
        visible: !profiles.uuid
        Layout.fillWidth: true
        implicitHeight: 34
        leftPadding: profiles.theme.rowPadding
        rightPadding: profiles.theme.rowPadding
        placeholderText: "Find a saved network"
        color: profiles.theme.ink
        placeholderTextColor: profiles.theme.muted
        font { family: profiles.face; pixelSize: 13 }
        background: Rectangle {
            color: profiles.theme.tile
            radius: profiles.theme.rowRadius
            border.color: filter.activeFocus ? profiles.theme.line : "transparent"
        }
    }
    RiceListView {
        id: savedList
        visible: !profiles.uuid
        Layout.fillWidth: true
        implicitHeight: Math.min(count, 8) * 35
        clip: true
        model: profiles.list.filter(item => item.name.toLowerCase().includes(filter.text.toLowerCase()))
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        delegate: RiceMenuLink {
            required property var modelData
            required property int index
            width: ListView.view.width
            height: 35
            theme: profiles.theme
            face: profiles.face
            text: modelData.name
            detail: modelData.uuid === profiles.info.uuid ? "Connected" : ""
            onActiveFocusChanged: if (activeFocus) savedList.currentIndex = index
            onClicked: profiles.uuid = modelData.uuid
        }
    }
    ColumnLayout {
        visible: !!profiles.profile && !profiles.confirming
        Layout.fillWidth: true
        spacing: 0
        Repeater {
            model: profiles.connected ? [
                ["Signal", Math.round(profiles.strength * 100) + "%", profiles.info.band],
                ["Security", profiles.security],
                ["Link speed", profiles.info.speed],
                ["IP address", profiles.info.ip],
                ["Router", profiles.info.gateway]
            ] : []
            RowLayout {
                required property var modelData
                visible: !!modelData[1]
                Layout.leftMargin: profiles.theme.rowPadding
                Layout.rightMargin: profiles.theme.rowPadding
                Layout.preferredHeight: 29
                Text {
                    Layout.fillWidth: true
                    text: modelData[0]
                    color: profiles.theme.ink
                    font { family: profiles.face; pixelSize: 13 }
                }
                Text {
                    text: modelData.slice(1).filter(Boolean).join(" · ")
                    color: profiles.theme.muted
                    font { family: profiles.face; pixelSize: 12 }
                }
            }
        }
        RiceMenuDivider { visible: profiles.connected; theme: profiles.theme }
        RiceMenuLink {
            theme: profiles.theme
            face: profiles.face
            text: "Auto-join"
            detail: profiles.profile?.auto ? "On" : "Off"
            forward: false
            enabled: !profiles.busy
            onClicked: profiles.run("change auto-join", ["connection", "modify", "uuid", profiles.uuid,
                "connection.autoconnect", profiles.profile.auto ? "no" : "yes"])
        }
        RiceMenuLink {
            theme: profiles.theme
            face: profiles.face
            forward: false
            enabled: profiles.radioOn && !profiles.busy
            text: profiles.connected ? "Disconnect" : "Connect"
            onClicked: profiles.run(profiles.connected ? "disconnect" : "connect",
                ["connection", profiles.connected ? "down" : "up", "uuid", profiles.uuid])
        }
        RiceMenuLink {
            theme: profiles.theme
            face: profiles.face
            enabled: !profiles.busy
            text: "Forget network…"
            onClicked: profiles.confirming = true
        }
    }
    Text {
        Layout.fillWidth: true
        Layout.margins: 10
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        text: profiles.feedback || (profiles.busy ? "Working…" : profiles.confirming ?
            "Forget this network? Its saved settings and password will be removed." :
            (!profiles.uuid && !savedList.count ? "No saved networks found" : ""))
        visible: !!text
        font { family: profiles.face; pixelSize: 13 }
        color: profiles.feedback ? profiles.theme.error : profiles.theme.secondary
    }
    RiceMenuLink {
        visible: profiles.confirming
        theme: profiles.theme
        face: profiles.face
        enabled: !profiles.busy
        text: "Forget network"
        forward: false
        onClicked: profiles.run("forget network", ["connection", "delete", "uuid", profiles.uuid])
    }
    RiceMenuLink {
        visible: profiles.confirming
        theme: profiles.theme
        face: profiles.face
        text: "Cancel"
        forward: false
        onClicked: profiles.back()
    }
}
