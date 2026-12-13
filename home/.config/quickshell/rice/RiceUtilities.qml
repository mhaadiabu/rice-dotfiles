import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: panel
    BackgroundEffect.blurRegion: Region { item: card; radius: card.radius }
    required property string face
    required property RiceTheme theme
    required property bool motionEnabled
    property string mode: ""
    property int barOffset: 0
    readonly property bool dropdown: barOffset > 0 && mode === "power" && !confirmPower
    signal backToControls()
    property var items: []
    property bool confirmPower: false
    property string pendingPower: ""
    readonly property var powerActions: [
        { name: "Lock Screen", key: "L", num: "1", icon: "system-lock-screen.svg", command: ["rice-lock"] },
        { name: "Sleep",       key: "S", num: "2", icon: "system-suspend.svg",     command: ["systemctl", "suspend"] },
        { name: "Log Out",     key: "E", num: "3", icon: "system-log-out.svg",     command: ["niri", "msg", "action", "quit", "--skip-confirmation"], confirm: true },
        { name: "Restart",     key: "R", num: "4", icon: "system-reboot.svg",      command: ["systemctl", "reboot"], confirm: true },
        { name: "Shut Down",   key: "P", num: "5", icon: "system-shutdown.svg",    command: ["systemctl", "poweroff"], confirm: true }
    ]

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "rice-utilities"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    color: "transparent"
    visible: mode !== ""

    function toggle(next, offset = 0) {
        barOffset = offset;
        if (mode === next) {
            mode = "";
            return;
        }
        if (next !== "clipboard" && next !== "wallpaper" && next !== "power") return;
        search.clear();
        pendingPower = "";
        confirmPower = false;
        items = [];
        mode = next;
        if (next !== "power") reader.running = true;
        Qt.callLater(() => next === "power" ? card.forceActiveFocus() : search.forceActiveFocus());
    }

    function activate(item) {
        if (!item) return;
        if (mode === "power" && item.confirm && pendingPower !== item.name) {
            pendingPower = item.name;
            confirmPower = true;
            return;
        }
        const command = mode === "power" ? item.command
            : mode === "wallpaper" ? ["rice-desktop", "set-wallpaper", item.location]
            : ["rice-desktop", "paste-history", item.id];
        mode = "";
        pendingPower = "";
        confirmPower = false;
        Quickshell.execDetached(command);
    }

    IpcHandler {
        target: "utilities"
        function toggle(mode: string): void { panel.toggle(mode); }
    }

    Process {
        id: reader
        property string requestedMode: ""
        onStarted: requestedMode = panel.mode
        command: panel.mode === "wallpaper" ? ["python3", Quickshell.shellPath("wallpapers.py")]
            : ["python3", Quickshell.shellPath("clipboard-history.py")]
        stdout: StdioCollector {
            onStreamFinished: {
                if (reader.requestedMode !== panel.mode) return;
                if (panel.mode === "wallpaper") {
                    try { panel.items = JSON.parse(text); }
                    catch (error) { console.warn("Could not read wallpapers:", error); }
                } else if (panel.mode === "clipboard") {
                    try { panel.items = JSON.parse(text); }
                    catch (error) { console.warn("Could not read clipboard:", error); }
                }
            }
        }
        onExited: if (panel.mode && panel.mode !== "power" && panel.mode !== requestedMode) running = true
    }

    Rectangle {
        anchors.fill: parent
        color: panel.dropdown ? "transparent" : panel.theme.scrim
    }

    TapHandler {
        onTapped: if (!card.contains(card.mapFromItem(null, point.position))) {
            if (panel.confirmPower) {
                panel.pendingPower = "";
                panel.confirmPower = false;
            } else {
                panel.mode = "";
            }
        }
    }

    RiceMenuSurface {
        id: card
        motionEnabled: panel.motionEnabled
        revealOrigin: panel.dropdown ? Item.TopRight : Item.Center
        x: panel.dropdown ? parent.width - width - panel.theme.popoverSide : Math.round((parent.width - width) / 2)
        y: panel.dropdown ? panel.barOffset + panel.theme.popoverTop : Math.round((parent.height - height) / 2)
        width: Math.min(parent.width - 40, panel.dropdown ? panel.theme.menuWidth : panel.mode === "power" ? 330 : 550)
        height: Math.min(parent.height - 52, body.implicitHeight + 2 * body.anchors.margins)
        color: panel.theme.surface
        radius: panel.dropdown ? panel.theme.menuRadius : panel.theme.radiusPanel
        border.width: 1
        border.color: panel.theme.line
        clip: true

        Keys.onEscapePressed: {
            if (panel.confirmPower) {
                panel.pendingPower = "";
                panel.confirmPower = false;
            } else if (panel.dropdown) {
                panel.mode = "";
                panel.backToControls();
            } else {
                panel.mode = "";
            }
        }

        Keys.onPressed: event => {
            if (panel.mode === "power" && !panel.confirmPower) {
                const keyText = event.text.toUpperCase();
                const matched = panel.powerActions.find(a => a.key === keyText || a.num === keyText);
                if (matched) {
                    panel.activate(matched);
                    event.accepted = true;
                    return;
                }
            } else if (panel.mode === "power" && panel.confirmPower) {
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    const action = panel.powerActions.find(a => a.name === panel.pendingPower);
                    if (action) {
                        panel.mode = "";
                        panel.pendingPower = "";
                        panel.confirmPower = false;
                        Quickshell.execDetached(action.command);
                    }
                    event.accepted = true;
                    return;
                }
            }

            if (event.key === Qt.Key_Down) {
                list.incrementCurrentIndex();
                event.accepted = true;
            } else if (event.key === Qt.Key_Up) {
                list.decrementCurrentIndex();
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (list.currentIndex >= 0 && list.currentIndex < list.model.length) {
                    panel.activate(list.model[list.currentIndex]);
                }
                event.accepted = true;
            }
        }

        ColumnLayout {
            id: body
            anchors.fill: parent
            anchors.margins: panel.dropdown ? panel.theme.menuInset : 16
            spacing: panel.dropdown ? 0 : 10

            RiceMenuLink {
                visible: panel.dropdown
                theme: panel.theme
                face: panel.face
                back: true
                text: "Power"
                onClicked: {
                    panel.mode = "";
                    panel.backToControls();
                }
            }
            RiceMenuDivider { theme: panel.theme; visible: panel.dropdown }

            RowLayout {
                visible: !panel.dropdown
                Layout.fillWidth: true
                spacing: 8
                Layout.bottomMargin: 2

                Text {
                    text: panel.mode === "power" ? (panel.confirmPower ? "Confirm " + panel.pendingPower : "Power")
                        : panel.mode === "wallpaper" ? "Wallpapers" : "Clipboard"
                    color: panel.theme.ink
                    font.family: panel.face
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                    Layout.fillWidth: true
                }

                Rectangle {
                    visible: panel.mode === "power" && !panel.confirmPower
                    width: 36
                    height: 20
                    radius: panel.theme.radiusSmall
                    color: panel.theme.tile
                    border.width: 1
                    border.color: panel.theme.selected
                    Text {
                        anchors.centerIn: parent
                        text: "ESC"
                        color: panel.theme.muted
                        font.family: panel.face
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }
                }
            }

            TextField {
                id: search
                Layout.fillWidth: true
                visible: panel.mode !== "power"
                placeholderText: panel.mode === "wallpaper" ? "Find a wallpaper" : "Find in clipboard"
                color: panel.theme.ink
                placeholderTextColor: panel.theme.muted
                selectionColor: panel.theme.accent
                selectedTextColor: "#ffffff"
                font.family: panel.face
                font.pixelSize: 15
                padding: 9
                background: Rectangle { radius: panel.theme.radiusControl; color: panel.theme.hover }
                onTextChanged: list.currentIndex = 0
                Keys.onDownPressed: list.incrementCurrentIndex()
                Keys.onUpPressed: list.decrementCurrentIndex()
                Keys.onReturnPressed: panel.activate(list.model[list.currentIndex])
            }

            // Power Confirmation Box
            ColumnLayout {
                visible: panel.confirmPower
                Layout.fillWidth: true
                spacing: 14
                Layout.topMargin: 4
                Layout.bottomMargin: 4

                Text {
                    Layout.fillWidth: true
                    text: panel.pendingPower + " the computer now? Unsaved work may be lost."
                    color: panel.theme.muted
                    font.family: panel.face
                    font.pixelSize: 13
                    wrapMode: Text.WordWrap
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Button {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        text: "Cancel"
                        font.family: panel.face
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        background: Rectangle {
                            radius: panel.theme.radiusControl
                            color: parent.hovered ? panel.theme.hover : panel.theme.tile
                            border.width: 1
                            border.color: panel.theme.line
                        }
                        contentItem: Text {
                            text: parent.text
                            font: parent.font
                            color: panel.theme.ink
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        onClicked: {
                            panel.pendingPower = "";
                            panel.confirmPower = false;
                        }
                    }

                    Button {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        text: panel.pendingPower
                        font.family: panel.face
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        background: Rectangle {
                            radius: panel.theme.radiusControl
                            color: parent.hovered ? "#e53935" : "#c62828"
                        }
                        contentItem: Text {
                            text: parent.text
                            font: parent.font
                            color: "#ffffff"
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        onClicked: {
                            const action = panel.powerActions.find(a => a.name === panel.pendingPower);
                            if (action) {
                                panel.mode = "";
                                panel.pendingPower = "";
                                panel.confirmPower = false;
                                Quickshell.execDetached(action.command);
                            }
                        }
                    }
                }
            }

            // Normal Options List
            RiceListView {
                id: list
                visible: !panel.confirmPower
                Layout.fillWidth: true
                Layout.fillHeight: true
                readonly property int rowHeight: panel.mode === "wallpaper" ? 70 : (panel.mode === "power" ? 34 : 68)
                implicitHeight: Math.min(350, Math.max(count, 1) * rowHeight)
                clip: true
                model: panel.mode === "power"
                    ? panel.powerActions
                    : panel.items.filter(item => [item.name, item.kind || "", item.detail || ""].join(" ").toLowerCase().includes(search.text.trim().toLowerCase()))
                ScrollBar.vertical: ScrollBar {
                    palette.mid: panel.theme.outline
                    palette.dark: panel.theme.ink
                }
                delegate: ItemDelegate {
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    height: list.rowHeight
                    hoverEnabled: true
                    padding: 4
                    leftPadding: 8
                    rightPadding: 8
                    Accessible.name: modelData.name

                    background: Rectangle {
                        radius: panel.theme.radiusControl
                        color: parent.hovered || parent.visualFocus || ((search.activeFocus || card.activeFocus) && index === list.currentIndex)
                            ? panel.theme.selected : "transparent"
                        border.width: 1
                        border.color: parent.hovered ? panel.theme.line : "transparent"
                    }

                    contentItem: RowLayout {
                        spacing: 12

                        // Icon container for power actions
                        Rectangle {
                            visible: panel.mode === "power" && Boolean(modelData.icon)
                            Layout.preferredWidth: 18
                            Layout.preferredHeight: 18
                            radius: panel.theme.radiusControl
                            color: "transparent"
                            Image {
                                anchors.centerIn: parent
                                source: modelData.icon ? Quickshell.shellPath("icons/mac-tahoe/" + modelData.icon) : ""
                                layer.enabled: !panel.theme.dark
                                layer.effect: MultiEffect {
                                    colorization: 1
                                    colorizationColor: panel.theme.ink
                                    brightness: 1
                                }
                                sourceSize.width: 16
                                sourceSize.height: 16
                                width: 16
                                height: 16
                            }
                        }

                        // Wallpaper preview
                        Rectangle {
                            visible: Boolean(modelData.url)
                            Layout.preferredWidth: 82
                            Layout.preferredHeight: 52
                            radius: panel.theme.radiusSmall
                            color: panel.theme.card
                            clip: true
                            Image {
                                anchors.fill: parent
                                source: modelData.url || ""
                                sourceSize.width: 164
                                sourceSize.height: 104
                                asynchronous: true
                                fillMode: panel.mode === "clipboard" ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3
                            Text {
                                Layout.fillWidth: true
                                text: modelData.name + (modelData.confirm ? "…" : "")
                                elide: Text.ElideRight
                                color: panel.theme.ink
                                font.family: panel.face
                                font.pixelSize: panel.mode === "power" ? 13 : 14
                                font.weight: Font.Medium
                            }
                            Text {
                                visible: panel.mode === "clipboard"
                                Layout.fillWidth: true
                                text: [modelData.kind || "Text", modelData.detail || ""].filter(Boolean).join(" · ")
                                elide: Text.ElideRight
                                color: panel.theme.muted
                                font.family: panel.face
                                font.pixelSize: 12
                            }
                        }

                        Text {
                            visible: panel.mode === "power"
                            text: modelData.key || ""
                            color: panel.theme.muted
                            font { family: panel.face; pixelSize: 12 }
                        }
                    }

                    onClicked: panel.activate(modelData)
                }

                Text {
                    visible: list.count === 0 && panel.mode !== "power"
                    text: search.text ? "No matches" : panel.mode === "wallpaper" ? "No wallpapers found" : "Clipboard history is empty"
                    color: panel.theme.muted
                    anchors.centerIn: parent
                    font.family: panel.face
                    font.pixelSize: 14
                }
            }
        }
    }
}
