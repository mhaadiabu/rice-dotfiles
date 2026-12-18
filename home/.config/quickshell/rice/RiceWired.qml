import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Networking

FocusScope {
    id: wired
    required property string face
    required property RiceTheme theme
    required property var device
    required property bool nested
    required property bool motionEnabled
    signal back()
    implicitWidth: theme.menuWidth
    implicitHeight: contents.implicitHeight + theme.menuInset * 2

    property var info: ({})
    property string infoDevice: ""
    property string feedback: ""
    property string readError: ""
    readonly property var profile: info.profile ?? null
    readonly property bool infoReady: !!device && infoDevice === device.name
    readonly property bool connected: device?.connected ?? false
    readonly property bool hasLink: device?.hasLink ?? false
    readonly property bool busy: action.running
    readonly property string statusText: feedback || readError || (busy ? "Working…" : "")
    readonly property int linkSpeed: device?.linkSpeed ?? 0
    readonly property string stateText: !device ? "No wired adapter"
        : connected ? "Connected"
        : device.state === ConnectionState.Connecting ? "Connecting…"
        : device.state === ConnectionState.Disconnecting ? "Disconnecting…"
        : !hasLink ? "No cable connected"
        : "Disconnected"

    function speedLabel() {
        if (!hasLink || linkSpeed <= 0) return "";
        return linkSpeed >= 1000 ? (linkSpeed / 1000) + " Gbps" : linkSpeed + " Mbps";
    }

    function refresh() {
        if (!device) {
            info = {};
            infoDevice = "";
            return;
        }
        if (reader.running) { reader.pending = true; return; }
        reader.deviceName = device.name;
        reader.command = ["python3", Quickshell.shellPath("wired-info.py"), device.name];
        reader.running = true;
    }

    function toggleConnection() {
        if (busy || !infoReady || !device || (!connected && !hasLink)) return;
        feedback = "";
        const uuid = info.uuid || profile?.uuid || "";
        if (connected) {
            action.command = ["nmcli", "-w", "20", "device", "disconnect", device.name];
        } else {
            action.command = uuid
                ? ["nmcli", "-w", "20", "connection", "up", "uuid", uuid]
                : ["nmcli", "-w", "20", "device", "connect", device.name];
        }
        action.operation = connected ? "disconnect" : "connect";
        action.running = true;
    }

    function toggleAutoConnect() {
        if (busy || !infoReady || !profile) return;
        feedback = "";
        action.command = ["nmcli", "connection", "modify", "uuid", profile.uuid,
            "connection.autoconnect", profile.auto ? "no" : "yes"];
        action.operation = "change auto-connect";
        action.running = true;
    }

    onVisibleChanged: {
        if (visible) { forceActiveFocus(); feedback = ""; refresh(); }
    }
    onDeviceChanged: {
        info = {};
        infoDevice = "";
        readError = "";
        feedback = "";
        if (visible) refresh();
    }

    Connections {
        target: wired.device

        function onConnectedChanged() { if (wired.visible) wired.refresh(); }
        function onStateChanged() { if (wired.visible) wired.refresh(); }
        function onHasLinkChanged() { if (wired.visible) wired.refresh(); }
    }

    Process {
        id: reader
        property string deviceName: ""
        property bool pending: false
        stdout: StdioCollector {
            onStreamFinished: {
                if (wired.device?.name !== reader.deviceName) return;
                try {
                    const data = JSON.parse(text);
                    if (data.device !== reader.deviceName) return;
                    wired.info = data;
                    wired.infoDevice = reader.deviceName;
                    wired.readError = "";
                } catch (error) {
                    wired.readError = "Couldn’t read wired settings.";
                }
            }
        }
        onExited: if (pending) { pending = false; Qt.callLater(wired.refresh); }
    }

    Process {
        id: action
        property string operation
        onExited: code => {
            if (code !== 0) wired.feedback = "Couldn’t " + operation + ". Try again.";
            wired.refresh();
        }
    }

    component Caption: Text {
        color: wired.theme.muted
        font.family: wired.face
        font.pixelSize: 13
        textFormat: Text.PlainText
    }

    MouseArea { anchors.fill: parent }

    RiceMenuSurface {
        anchors.fill: parent
        color: wired.theme.surface
        border.color: wired.theme.line
        radius: wired.theme.menuRadius
        motionEnabled: wired.motionEnabled

        ColumnLayout {
            id: contents
            x: wired.theme.menuInset
            y: wired.theme.menuInset
            width: parent.width - wired.theme.menuInset * 2
            spacing: 3

            RiceMenuLink {
                visible: wired.nested
                theme: wired.theme
                face: wired.face
                back: true
                text: "Wired"
                onClicked: wired.back()
            }
            Caption {
                visible: !wired.nested
                Layout.fillWidth: true
                Layout.leftMargin: wired.theme.rowPadding
                Layout.preferredHeight: 34
                verticalAlignment: Text.AlignVCenter
                text: "Wired"
                color: wired.theme.ink
                font.pixelSize: 14
                font.weight: Font.DemiBold
            }

            RiceMenuDivider { theme: wired.theme }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: wired.theme.rowPadding
                Layout.rightMargin: wired.theme.rowPadding
                Layout.preferredHeight: 34
                Text {
                    Layout.fillWidth: true
                    text: wired.stateText
                    textFormat: Text.PlainText
                    color: wired.theme.ink
                    elide: Text.ElideRight
                    font { family: wired.face; pixelSize: 13; weight: Font.Medium }
                }
                Text {
                    visible: text.length > 0
                    text: wired.speedLabel()
                    color: wired.theme.muted
                    font { family: wired.face; pixelSize: 12 }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Repeater {
                    model: [
                        ["Profile", wired.profile?.name ?? ""],
                        ["Interface", wired.device?.name ?? ""],
                        ["IP address", wired.connected ? wired.info.ip ?? "" : ""],
                        ["Router", wired.connected ? wired.info.gateway ?? "" : ""]
                    ]
                    RowLayout {
                        required property var modelData
                        visible: !!modelData[1]
                        Layout.leftMargin: wired.theme.rowPadding
                        Layout.rightMargin: wired.theme.rowPadding
                        Layout.preferredHeight: 29
                        Text {
                            Layout.fillWidth: true
                            text: modelData[0]
                            textFormat: Text.PlainText
                            color: wired.theme.ink
                            font { family: wired.face; pixelSize: 13 }
                        }
                        Text {
                            Layout.maximumWidth: wired.theme.menuWidth * 0.58
                            horizontalAlignment: Text.AlignRight
                            text: modelData[1]
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: wired.theme.muted
                            font { family: wired.face; pixelSize: 12 }
                        }
                    }
                }
            }

            RiceMenuDivider {
                theme: wired.theme
                visible: !!wired.profile || wired.connected || wired.hasLink
            }
            RiceMenuLink {
                visible: !!wired.profile
                theme: wired.theme
                face: wired.face
                text: "Auto-connect"
                detail: wired.profile?.auto ? "On" : "Off"
                forward: false
                enabled: !wired.busy
                onClicked: wired.toggleAutoConnect()
            }
            RiceMenuLink {
                visible: wired.connected || wired.hasLink
                theme: wired.theme
                face: wired.face
                text: wired.connected ? "Disconnect" : "Connect"
                forward: false
                enabled: !wired.busy
                onClicked: wired.toggleConnection()
            }
            Caption {
                Layout.fillWidth: true
                Layout.margins: 10
                visible: !wired.connected && !wired.hasLink
                wrapMode: Text.Wrap
                text: "Connect an Ethernet cable to use this port."
            }
            Text {
                Layout.fillWidth: true
                Layout.margins: 10
                visible: wired.statusText.length > 0
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                text: wired.statusText
                color: wired.feedback || wired.readError ? wired.theme.error : wired.theme.secondary
                font { family: wired.face; pixelSize: 13 }
            }
        }
    }
}
