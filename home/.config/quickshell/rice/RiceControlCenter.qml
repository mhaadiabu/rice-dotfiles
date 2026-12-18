import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Networking

FocusScope {
    id: center

    required property string face
    required property var audio
    required property WifiDevice wifiDevice
    required property bool dnd
    property bool soundOnly: false
    required property RiceTheme theme
    property bool recording: false
    property int brightness: -1
    property int pendingBrightness: -1
    property var outputs: []
    property bool showDisconnected: false
    readonly property var currentOutput: outputs.find(item => item.active)
    readonly property var routes: outputs.filter(item => item.available || item.active || showDisconnected)
    readonly property int disconnected: outputs.filter(item => !item.available && !item.active).length
    property string feedback: ""
    readonly property BluetoothAdapter bluetooth: Bluetooth.defaultAdapter
    property bool hotspot: false
    readonly property string networkName: wifiDevice?.networks.values.find(network => network.connected)?.name ?? ""
    readonly property WiredDevice wiredDevice: Networking.devices.values.find(device =>
        device.type === DeviceType.Wired && device.connected)
        ?? Networking.devices.values.find(device => device.type === DeviceType.Wired) ?? null
    readonly property bool wiredConnected: wiredDevice?.connected ?? false
    readonly property string wiredDetail: {
        const device = wiredDevice;
        if (!device) return "Unavailable";
        if (device.connected) return "Connected";
        if (device.state === ConnectionState.Connecting) return "Connecting…";
        if (device.state === ConnectionState.Disconnecting) return "Disconnecting…";
        if (!device.hasLink) return "Unplugged";
        return "Disconnected";
    }
    signal toggleDnd()
    required property bool nested
    required property bool reduceMotion
    signal back()
    signal openDesktop()
    signal openSound()
    signal openWifi()
    signal openWired()
    signal openPower()

    implicitWidth: theme.menuWidth
    implicitHeight: contents.implicitHeight + theme.menuInset * 2
    property bool systemMotion: true
    readonly property bool motionEnabled: systemMotion && !reduceMotion

    onVisibleChanged: {
        if (visible) {
            forceActiveFocus();
            feedback = "";
            status.running = true;
            showDisconnected = false;
            readOutputs.running = true;
        }
    }
    onSoundOnlyChanged: {
        if (!visible) return;
        forceActiveFocus();
        showDisconnected = false;
        if (soundOnly) readOutputs.running = true;
        Qt.callLater(() => { if (center.visible) panel.reveal(); });
    }

    Process {
        id: status
        command: ["sh", Quickshell.shellPath("control-status.sh")]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const values = text.trim().split("|");
                if (values.length !== 5) return;
                if (!setBrightness.running && center.pendingBrightness < 0)
                    center.brightness = values[0] ? Number(values[0]) : -1;
                if (!appearance.running && values[1]) center.theme.dark = values[1] !== "'prefer-light'";
                center.recording = values[2] === "1";
                center.systemMotion = values[3] !== "false";
                center.hotspot = values[4] === "1";
            }
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: status.running = true
    }

    function applyBrightness() {
        if (setBrightness.running || pendingBrightness < 0) return;
        setBrightness.command = ["brightnessctl", "-c", "backlight", "--min-value=1", "set", pendingBrightness + "%"];
        pendingBrightness = -1;
        setBrightness.running = true;
    }

    Process {
        id: setBrightness
        onExited: code => {
            if (code !== 0) center.feedback = "Couldn't change brightness";
            center.applyBrightness();
        }
    }

    Process {
        id: appearance
        onExited: code => {
            if (code !== 0) center.feedback = "Couldn't change appearance";
            status.running = true;
        }
    }

    Process {
        id: hotspotAction
        property string action
        onExited: code => {
            if (code !== 0) center.feedback = action === "copy" ? "Couldn't copy the password" : "Couldn't change hotspot";
            else if (action === "copy") center.feedback = "Password copied";
        }
    }

    function runHotspot(action) {
        if (hotspotAction.running || !wifiDevice) return;
        feedback = "";
        hotspotAction.action = action;
        hotspotAction.command = ["sh", Quickshell.shellPath("hotspot.sh"), wifiDevice.name, action];
        hotspotAction.running = true;
    }

    Timer {
        interval: 2000
        running: center.visible && center.soundOnly
        repeat: true
        onTriggered: if (!setOutput.running) readOutputs.running = true
    }

    Process {
        id: readOutputs
        property string previous: ""
        command: ["python3", Quickshell.shellPath("audio-outputs.py")]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text === readOutputs.previous) return;
                try {
                    center.outputs = JSON.parse(text);
                    readOutputs.previous = text;
                }
                catch (error) { console.warn("Could not read audio outputs:", error); }
            }
        }
    }

    Process {
        id: setOutput
        onExited: code => {
            if (code !== 0) center.feedback = "Couldn't switch audio output";
            readOutputs.running = true;
        }
    }

    component Glyph: Image {
        id: image
        property string glyph
        property color tint: center.theme.ink
        source: Quickshell.shellPath("icons/mac-tahoe/" + glyph + ".svg")
        sourceSize.width: 18
        sourceSize.height: 18
        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: 1
            colorizationColor: image.tint
            brightness: 1
        }
    }

    component LevelSlider: Slider {
        id: slider
        Layout.fillWidth: true
        implicitHeight: 26
        padding: 3
        stepSize: 1
        to: 100
        hoverEnabled: true

        HoverHandler { cursorShape: Qt.PointingHandCursor }

        background: Rectangle {
            x: slider.leftPadding
            y: (slider.height - height) / 2
            width: slider.availableWidth
            height: 4
            radius: height / 2
            color: center.theme.hover
            border.width: slider.visualFocus ? 1 : 0
            border.color: center.theme.accent
            Rectangle {
                width: slider.handle.x - slider.leftPadding + slider.handle.width / 2
                height: parent.height
                radius: parent.radius
                color: slider.enabled ? center.theme.secondary : center.theme.tile
            }
        }

        handle: Rectangle {
            x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
            y: (slider.height - height) / 2
            width: 13
            height: width
            border.color: "#26000000"
            radius: height / 2
            color: slider.pressed ? "#dceaff" : "#ffffff"
            opacity: slider.enabled ? 1 : 0.35
        }
    }

    component Label: Text {
        color: center.theme.ink
        font { family: center.face; pixelSize: 13; weight: Font.Medium }
    }

    component TextButton: Button {
        id: textButton
        hoverEnabled: true
        font { family: center.face; pixelSize: 12 }
        palette.buttonText: center.theme.ink
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        background: Rectangle {
            radius: center.theme.radiusControl
            color: textButton.hovered || textButton.visualFocus ? center.theme.hover : center.theme.tile
        }
    }

    MouseArea { anchors.fill: parent }

    RiceMenuSurface {
        id: panel
        anchors.fill: parent
        motionEnabled: center.motionEnabled
        radius: center.theme.menuRadius
        color: center.theme.surface
        border.color: center.theme.line
        border.width: 1

        ColumnLayout {
            id: contents
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: center.theme.menuInset }
            spacing: 0

            RowLayout {
                visible: center.soundOnly
                Layout.fillWidth: true
                RiceMenuLink {
                    visible: center.nested
                    face: center.face
                    theme: center.theme
                    back: true
                    text: "Sound"
                    onClicked: center.back()
                }
                Label {
                    visible: !center.nested
                    Layout.leftMargin: center.theme.rowPadding
                    Layout.preferredHeight: 34
                    verticalAlignment: Text.AlignVCenter
                    text: "Sound"
                }
                Item { Layout.fillWidth: true }
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: !center.soundOnly
                spacing: 0
                RiceMenuLink {
                    face: center.face
                    theme: center.theme
                    forward: true
                    text: "Wi-Fi"
                    glyph: "wifi"
                    enabled: center.wifiDevice !== null && Networking.wifiHardwareEnabled && !hotspotAction.running
                    active: Networking.wifiEnabled && Networking.wifiHardwareEnabled
                    detail: active ? center.networkName || "On" : enabled ? "Off" : "Unavailable"
                    onClicked: center.openWifi()
                }
                RiceMenuLink {
                    face: center.face
                    theme: center.theme
                    forward: false
                    text: "Bluetooth"
                    glyph: "bluetooth"
                    enabled: center.bluetooth !== null
                    active: center.bluetooth?.enabled ?? false
                    detail: center.bluetooth === null ? "Unavailable" : active ? "On" : "Off"
                    onClicked: if (center.bluetooth) center.bluetooth.enabled = !center.bluetooth.enabled
                }
                RiceMenuLink {
                    face: center.face
                    theme: center.theme
                    forward: true
                    text: "Wired"
                    glyph: "wired"
                    enabled: center.wiredDevice !== null
                    active: center.wiredConnected
                    detail: center.wiredDetail
                    onClicked: center.openWired()
                }
                RiceMenuLink {
                    face: center.face
                    theme: center.theme
                    forward: false
                    text: "Hotspot"
                    glyph: "hotspot"
                    enabled: center.wifiDevice !== null && Networking.wifiEnabled && Networking.wifiHardwareEnabled && !hotspotAction.running
                    active: center.hotspot
                    detail: hotspotAction.running && hotspotAction.action !== "copy" ? "Working…"
                        : active ? "On" : enabled ? "Off" : "Wi-Fi required"
                    onClicked: center.runHotspot(active ? "off" : "on")
                }
                RiceMenuLink {
                    face: center.face
                    theme: center.theme
                    forward: false
                    text: "Do Not Disturb"
                    glyph: "dnd"
                    active: center.dnd
                    detail: active ? "On" : "Off"
                    onClicked: center.toggleDnd()
                }
                RiceMenuLink {
                    face: center.face
                    theme: center.theme
                    forward: false
                    text: "Appearance"
                    glyph: "appearance"
                    active: center.theme.dark
                    enabled: !appearance.running
                    detail: center.theme.dark ? "Dark" : "Light"
                    onClicked: {
                        appearance.command = ["gsettings", "set", "org.gnome.desktop.interface", "color-scheme",
                            center.theme.dark ? "prefer-light" : "prefer-dark"];
                        appearance.running = true;
                    }
                }
            }

            TextButton {
                visible: !center.soundOnly && center.hotspot
                enabled: !hotspotAction.running
                text: "Copy hotspot password"
                onClicked: center.runHotspot("copy")
            }

            RiceMenuDivider { theme: center.theme; visible: !center.soundOnly }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 8
                Layout.rightMargin: 10
                spacing: 1
                RowLayout {
                    visible: !center.soundOnly
                    spacing: 8
                    Item {
                        Layout.preferredWidth: 24
                        Layout.preferredHeight: 28
                        Glyph {
                            anchors.centerIn: parent
                            glyph: "display-brightness-symbolic"
                        }
                    }
                    LevelSlider {
                        Accessible.name: "Brightness"
                        from: 1
                        enabled: center.brightness >= 0
                        value: Math.max(1, center.brightness)
                        onMoved: {
                            center.brightness = Math.round(value);
                            center.pendingBrightness = center.brightness;
                            center.applyBrightness();
                        }
                    }
                    Text {
                        Layout.preferredWidth: 38
                        horizontalAlignment: Text.AlignRight
                        text: center.brightness < 0 ? "–" : center.brightness + "%"
                        color: center.theme.muted
                        font { family: center.face; pixelSize: 12 }
                    }
                }
                RowLayout {
                    spacing: 8
                    Button {
                        id: muteButton
                        Layout.preferredWidth: 24
                        Layout.preferredHeight: 28
                        enabled: !!center.audio
                        hoverEnabled: true
                        Accessible.name: center.audio?.muted ? "Unmute" : "Mute"
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        background: Rectangle {
                            radius: center.theme.radiusControl
                            color: muteButton.hovered || muteButton.visualFocus ? center.theme.hover : "transparent"
                        }
                        RiceBarGlyph {
                            anchors.centerIn: parent
                            width: implicitWidth
                            height: implicitHeight
                            glyph: "sound"
                            ink: center.theme.ink
                            level: center.audio?.volume ?? 0
                            muted: !center.audio || center.audio.muted
                        }
                        onClicked: center.audio.muted = !center.audio.muted
                    }
                    LevelSlider {
                        Accessible.name: "Volume"
                        enabled: !!center.audio
                        value: (center.audio?.volume ?? 0) * 100
                        onMoved: if (center.audio) center.audio.volume = value / 100
                    }
                    Text {
                        Layout.preferredWidth: 38
                        horizontalAlignment: Text.AlignRight
                        text: !center.audio ? "–" : center.audio.muted ? "Muted" : Math.round(center.audio.volume * 100) + "%"
                        color: center.theme.muted
                        font { family: center.face; pixelSize: 12 }
                    }
                }
            }

            RiceMenuLink {
                face: center.face
                theme: center.theme
                forward: true
                visible: !center.soundOnly
                text: "Sound output"
                detail: center.currentOutput?.name ?? ""
                glyph: "sound"
                onClicked: center.openSound()
            }
            RiceMenuDivider { theme: center.theme }
            RiceMenuLink {
                face: center.face
                theme: center.theme
                forward: true
                visible: !center.soundOnly
                text: "Desktop settings"
                glyph: "controls"
                onClicked: center.openDesktop()
            }
            RiceMenuLink {
                face: center.face
                theme: center.theme
                forward: false
                visible: !center.soundOnly
                text: "Power…"
                glyph: "power"
                onClicked: center.openPower()
            }

            ColumnLayout {
                visible: center.soundOnly
                Layout.fillWidth: true
                spacing: 0
                Label {
                    Layout.leftMargin: center.theme.rowPadding
                    Layout.preferredHeight: 30
                    verticalAlignment: Text.AlignVCenter
                    text: center.outputs.length ? "Output device" : readOutputs.running ? "Looking for devices…" : "No audio outputs"
                    color: center.theme.muted
                    font.pixelSize: 12
                }
                RiceListView {
                    id: outputList
                    Layout.fillWidth: true
                    implicitHeight: Math.min(count, 6) * 38
                    clip: true
                    model: center.routes
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                    delegate: Button {
                        id: outputRow
                        required property var modelData
                        required property int index
                        width: ListView.view.width
                        height: 38
                        horizontalPadding: center.theme.rowPadding
                        onActiveFocusChanged: if (activeFocus) outputList.currentIndex = index
                        enabled: modelData.available && !setOutput.running
                        hoverEnabled: true
                        Accessible.role: Accessible.RadioButton
                        Accessible.checked: modelData.active
                        Accessible.name: modelData.name
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        background: Rectangle {
                            radius: center.theme.rowRadius
                            color: outputRow.hovered || outputRow.visualFocus ? center.theme.hover
                                : outputRow.modelData.active ? center.theme.tile : "transparent"
                        }
                        contentItem: RowLayout {
                            spacing: 12
                            opacity: outputRow.modelData.available ? 1 : 0.6
                            RiceBarGlyph { glyph: outputRow.modelData.glyph; ink: center.theme.secondary }
                            Text {
                                Layout.fillWidth: true
                                text: outputRow.modelData.name
                                textFormat: Text.PlainText
                                color: center.theme.ink
                                elide: Text.ElideRight
                                font { family: center.face; pixelSize: 13; weight: Font.Medium }
                            }
                            Text {
                                visible: !outputRow.modelData.available
                                text: "Disconnected"
                                color: center.theme.muted
                                font { family: center.face; pixelSize: 12 }
                            }
                            RiceBarGlyph { visible: outputRow.modelData.active; glyph: "check"; ink: center.theme.ink }
                        }
                        onClicked: {
                            if (modelData.active) return;
                            center.feedback = "";
                            setOutput.command = ["python3", Quickshell.shellPath("audio-outputs.py"), modelData.sink, modelData.port];
                            setOutput.running = true;
                        }
                    }
                }
                RiceMenuLink {
                    theme: center.theme
                    face: center.face
                    visible: center.disconnected > 0
                    text: center.showDisconnected ? "Hide disconnected" : "Show disconnected"
                    detail: String(center.disconnected)
                    forward: false
                    onClicked: center.showDisconnected = !center.showDisconnected
                }
            }

            Text {
                Layout.fillWidth: true
                visible: center.feedback.length > 0
                text: center.feedback
                color: center.theme.muted
                font { family: center.face; pixelSize: 12 }
            }
        }
    }
}
