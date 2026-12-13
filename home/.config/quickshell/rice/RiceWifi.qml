import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking

FocusScope {
    id: wifi
    required property string face
    required property RiceTheme theme

    readonly property WifiDevice adapter: Networking.devices.values.find(device => device.type === DeviceType.Wifi) ?? null
    readonly property bool radioOn: Networking.wifiEnabled && Networking.wifiHardwareEnabled
    readonly property var networks: adapter?.networks.values ?? []
    readonly property WifiNetwork connectedNetwork: networks.find(network => network.connected) ?? null
    property WifiNetwork selected: null
    property string phase: "idle"
    property string errorText: ""
    property bool usedPassword: false
    readonly property bool joining: phase === "joining"
    readonly property bool asksForPassword: phase === "password"

    required property bool nested
    signal back()
    implicitWidth: theme.menuWidth
    implicitHeight: contents.implicitHeight + theme.menuInset * 2
    required property bool motionEnabled

    function goBack() {
        if (profiles.browsing) profiles.back();
        else if (selected && !joining) reset();
        else return false;
        return true;
    }

    onConnectedNetworkChanged: if (visible) Qt.callLater(profiles.refresh)

    function supportsPassword(network) {
        return [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(network.security);
    }

    function securityLabel(network) {
        if (network.security === WifiSecurityType.Open) return "Open network";
        if (network.security === WifiSecurityType.Owe) return "Enhanced Open";
        if (network.security === WifiSecurityType.Sae) return "WPA3 Personal";
        if (network.security === WifiSecurityType.Wpa2Psk) return "WPA2 Personal";
        if (network.security === WifiSecurityType.WpaPsk) return "WPA Personal";
        if ([WifiSecurityType.WpaEap, WifiSecurityType.Wpa2Eap, WifiSecurityType.Wpa3SuiteB192].includes(network.security))
            return "Enterprise network";
        return "Secured network";
    }

    function reset() {
        deadline.stop();
        secret.clear();
        reveal.checked = false;
        errorText = "";
        usedPassword = false;
        phase = "idle";
        selected = null;
    }

    function choose(network) {
        selected = network;
        errorText = "";
        if (network.known || network.security === WifiSecurityType.Open || network.security === WifiSecurityType.Owe) {
            phase = "confirm";
        } else if (supportsPassword(network)) {
            phase = "password";
            Qt.callLater(() => { if (wifi.visible && wifi.asksForPassword) secret.forceActiveFocus(); });
        } else {
            phase = "unsupported";
        }
    }

    function join() {
        if (!selected || joining || selected.stateChanging) return;
        if (asksForPassword && !secret.length) return;
        usedPassword = asksForPassword;
        const password = asksForPassword ? secret.text : "";
        secret.clear();
        reveal.checked = false;
        errorText = "";
        phase = "joining";
        deadline.restart();
        if (password) selected.connectWithPsk(password);
        else selected.connect();
    }

    function fail(message, needsPassword) {
        deadline.stop();
        errorText = message;
        phase = needsPassword ? "password" : "confirm";
        if (needsPassword && visible) Qt.callLater(() => secret.forceActiveFocus());
    }

    onVisibleChanged: {
        if (visible) { forceActiveFocus(); scanWait.restart(); profiles.refresh(); }
        else { profiles.reset(); if (!joining) reset(); }
    }
    onRadioOnChanged: { if (!radioOn) reset(); else if (visible) scanWait.restart(); }
    onSelectedChanged: if (!selected && phase !== "idle") reset()

    Binding {
        target: wifi.adapter
        property: "scannerEnabled"
        value: wifi.visible && wifi.radioOn
        when: wifi.adapter !== null
        restoreMode: Binding.RestoreNone
    }

    Timer {
        id: scanWait
        interval: 6000
    }
    Timer {
        id: deadline
        interval: 40000
        onTriggered: wifi.fail("This is taking longer than expected. Check the signal and try again.", wifi.usedPassword)
    }

    Connections {
        target: wifi.selected

        function onConnectedChanged() {
            if (wifi.selected?.connected) wifi.reset();
        }

        function onConnectionFailed(reason) {
            if (!wifi.joining) return;
            if (reason === ConnectionFailReason.NoSecrets && wifi.supportsPassword(wifi.selected)) {
                wifi.fail("Check the password and try again.", true);
            } else if (reason === ConnectionFailReason.WifiNetworkLost) {
                wifi.fail("The network is out of range.", wifi.usedPassword);
            } else if (reason === ConnectionFailReason.WifiAuthTimeout) {
                wifi.fail("The network did not respond. Try again.", wifi.usedPassword);
            } else {
                wifi.fail("Could not join this network. Try again.", wifi.usedPassword);
            }
        }
    }

    component Caption: Text {
        color: wifi.theme.muted
        font.family: wifi.face
        font.pixelSize: 13
        textFormat: Text.PlainText
    }

    component Action: Button {
        id: control
        property bool primary: false
        font.family: wifi.face
        font.pixelSize: 13
        leftPadding: 12
        rightPadding: 12
        topPadding: 6
        bottomPadding: 6
        palette.buttonText: primary && enabled ? wifi.theme.inverseInk : wifi.theme.ink
        background: Rectangle {
            radius: wifi.theme.rowRadius
            color: control.primary ? (control.enabled ? wifi.theme.ink : wifi.theme.card)
                : control.hovered || control.visualFocus ? wifi.theme.hover : wifi.theme.card
        }
    }

    component Signal: Row {
        id: bars
        required property real strength
        spacing: 2

        Repeater {
            model: 4
            Rectangle {
                required property int index
                anchors.bottom: parent.bottom
                width: 2
                height: 4 + index * 2
                radius: 1
                color: bars.strength >= (index + 1) / 4 - 0.12 ? wifi.theme.ink : wifi.theme.line
            }
        }
    }

    MouseArea { anchors.fill: parent }

    RiceMenuSurface {
        anchors.fill: parent
        color: wifi.theme.surface
        border.color: wifi.theme.line
        radius: wifi.theme.menuRadius
        motionEnabled: wifi.motionEnabled

        ColumnLayout {
            id: contents
            x: wifi.theme.menuInset
            y: wifi.theme.menuInset
            width: parent.width - wifi.theme.menuInset * 2
            spacing: 3

            RiceWifiProfiles {
                id: profiles
                theme: wifi.theme
                face: wifi.face
                device: wifi.adapter?.name ?? ""
                radioOn: wifi.radioOn
                strength: wifi.connectedNetwork?.signalStrength ?? 0
                security: wifi.connectedNetwork ? wifi.securityLabel(wifi.connectedNetwork) : ""
            }

            RowLayout {
                visible: !profiles.browsing
                Layout.fillWidth: true

                RiceMenuLink {
                    visible: wifi.nested
                    theme: wifi.theme
                    face: wifi.face
                    back: true
                    text: "Wi-Fi"
                    onClicked: wifi.back()
                }
                Item { Layout.fillWidth: true; visible: wifi.nested }
                Caption {
                    visible: !wifi.nested
                    Layout.fillWidth: true
                    text: "Wi-Fi"
                    color: wifi.theme.ink
                    Layout.leftMargin: wifi.theme.rowPadding
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }

                Switch {
                    id: radioSwitch
                    padding: 7
                    checked: wifi.radioOn
                    enabled: wifi.adapter !== null && Networking.wifiHardwareEnabled && !wifi.joining
                    Accessible.name: "Wi-Fi"
                    onToggled: Networking.wifiEnabled = checked

                    indicator: Rectangle {
                        implicitWidth: 36
                        implicitHeight: 20
                        x: radioSwitch.leftPadding
                        anchors.verticalCenter: parent.verticalCenter
                        radius: height / 2
                        color: radioSwitch.checked
                            ? (radioSwitch.enabled ? wifi.theme.accent : wifi.theme.outline)
                            : (radioSwitch.enabled ? wifi.theme.hover : wifi.theme.card)
                        border.color: radioSwitch.visualFocus ? wifi.theme.ink
                            : radioSwitch.checked ? "transparent" : wifi.theme.outline

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            x: radioSwitch.checked ? parent.width - width - 3 : 3
                            width: 14
                            height: 14
                            radius: height / 2
                            color: radioSwitch.enabled ? "#ffffff" : wifi.theme.muted
                        }
                    }
                }
            }

            Caption {
                Layout.fillWidth: true
                visible: !profiles.browsing && (!wifi.radioOn || !wifi.adapter)
                Layout.margins: 10
                text: !wifi.adapter ? "Wi-Fi adapter unavailable"
                    : !Networking.wifiHardwareEnabled ? "Wi-Fi is blocked by hardware" : "Wi-Fi is off"
            }

            RiceMenuLink {
                visible: !profiles.browsing && wifi.radioOn && !!wifi.connectedNetwork && !wifi.selected
                theme: wifi.theme
                face: wifi.face
                glyph: "check"
                text: wifi.connectedNetwork?.name ?? ""
                detail: "Connected"
                enabled: !!profiles.info.uuid
                onClicked: profiles.uuid = profiles.info.uuid
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: !profiles.browsing && wifi.radioOn && !!wifi.adapter && wifi.phase === "idle"
                spacing: 0
                RiceMenuDivider { theme: wifi.theme }
                RowLayout {
                    Layout.fillWidth: true
                    Caption { Layout.leftMargin: wifi.theme.rowPadding; Layout.fillWidth: true; text: "Nearby networks"; font.pixelSize: 12 }
                    Action {
                        text: profiles.busy ? "Refreshing…" : "Refresh"
                        enabled: !profiles.busy
                        onClicked: {
                            scanWait.restart();
                            profiles.run("refresh networks", ["device", "wifi", "rescan", "ifname", profiles.device]);
                        }
                    }
                }
                Caption {
                    Layout.fillWidth: true
                    Layout.leftMargin: 11
                    Layout.topMargin: 7
                    Layout.bottomMargin: 7
                    visible: nearby.count === 0
                    text: scanWait.running ? "Looking for networks…" : "No other networks found"
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: nearby.height + 8
                    visible: nearby.count > 0
                    color: "transparent"

                RiceListView {
                    id: nearby
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                    y: 4
                    width: parent.width
                    height: Math.min(count * 46, 230)
                    visible: count > 0
                    clip: true

                    model: ScriptModel {
                        values: Array.from(wifi.networks).filter(network => network.name && !network.connected
                            && (network.signalStrength > 0 || network.stateChanging)).sort((a, b) =>
                            Number(b.known) - Number(a.known) || a.name.localeCompare(b.name))
                    }

                    delegate: Button {
                        id: networkButton
                        required property int index
                        onActiveFocusChanged: if (activeFocus) nearby.currentIndex = index
                        required property WifiNetwork modelData
                        width: ListView.view.width
                        height: 46
                        horizontalPadding: wifi.theme.rowPadding
                        verticalPadding: 3
                        Accessible.name: modelData.name + ", " + wifi.securityLabel(modelData)
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        onClicked: wifi.choose(modelData)
                        contentItem: RowLayout {
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Caption {
                                    Layout.fillWidth: true
                                    text: networkButton.modelData.name
                                    color: wifi.theme.ink
                                    elide: Text.ElideRight
                                }
                                Caption {
                                    text: networkButton.modelData.known ? "Saved" : wifi.securityLabel(networkButton.modelData)
                                    font.pixelSize: 11
                                }
                            }
                            Signal { strength: networkButton.modelData.signalStrength }
                        }
                        background: Rectangle {
                            radius: wifi.theme.rowRadius
                            color: networkButton.hovered || networkButton.visualFocus ? wifi.theme.hover : "transparent"
                        }
                    }
                }
                }
            }

            Caption {
                visible: !profiles.browsing && !!profiles.feedback
                text: profiles.feedback
                color: wifi.theme.error
                Layout.leftMargin: wifi.theme.rowPadding
            }
            RiceMenuDivider { theme: wifi.theme; visible: !profiles.browsing && !wifi.selected }
            RiceMenuLink {
                theme: wifi.theme
                face: wifi.face
                visible: !profiles.browsing && !wifi.selected
                text: "Saved networks"
                detail: String(profiles.list.length)
                onClicked: profiles.saved = true
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.margins: 7
                visible: wifi.radioOn && wifi.selected !== null
                spacing: 8

                Caption {
                    Layout.fillWidth: true
                    text: wifi.selected?.name ?? ""
                    elide: Text.ElideRight
                    color: wifi.theme.ink
                    font.weight: Font.DemiBold
                    font.pixelSize: 16
                }

                Caption {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: wifi.errorText || (wifi.joining ? "Joining…"
                        : wifi.phase === "unsupported" ? "This network needs a configured connection profile."
                        : wifi.asksForPassword ? "Enter the network password to join."
                        : wifi.selected?.known ? "Use the saved connection."
                        : "Join this network?")
                    color: wifi.errorText ? wifi.theme.error : wifi.theme.muted
                }

                RowLayout {
                    Layout.fillWidth: true
                    visible: wifi.asksForPassword
                    spacing: 6
                    TextField {
                        id: secret
                        Layout.fillWidth: true
                        placeholderText: "Password"
                        Accessible.name: "Wi-Fi password"
                        echoMode: reveal.checked ? TextInput.Normal : TextInput.Password
                        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                        font.family: wifi.face
                        font.pixelSize: 13
                        color: wifi.theme.ink
                        placeholderTextColor: wifi.theme.muted
                        selectionColor: wifi.theme.accent
                        selectedTextColor: "#ffffff"
                        onAccepted: wifi.join()
                        background: Rectangle {
                            color: wifi.theme.card
                            radius: wifi.theme.rowRadius
                            border.color: secret.activeFocus ? wifi.theme.accent : wifi.theme.outline
                        }
                    }
                    Action {
                        id: reveal
                        text: checked ? "Hide" : "Show"
                        Accessible.name: checked ? "Hide password" : "Show password"
                        checkable: true
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Item { Layout.fillWidth: true }
                    Action {
                        text: "Back"
                        visible: !wifi.joining
                        onClicked: wifi.reset()
                    }
                    Action {
                        primary: true
                        visible: wifi.phase !== "unsupported"
                        enabled: !wifi.joining && !wifi.selected?.stateChanging && (!wifi.asksForPassword || secret.length > 0)
                        text: wifi.joining ? "Joining…" : wifi.errorText && !wifi.asksForPassword ? "Retry" : "Join"
                        onClicked: wifi.join()
                    }
                }
            }
        }
    }
}
