import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland

ShellRoot {
    id: root
    property string status: ""
    property bool authenticated: false
    property var submittingField: null

    Component.onCompleted: {
        QuickshellSettings.watchFiles = false;
        lock.locked = true;
    }

    IpcHandler {
        target: "lock"
        function secure(): bool { return lock.secure; }
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    PamContext {
        id: pam
        config: "hyprlock"
        user: Quickshell.env("USER")
        onPamMessage: {
            if (!responseRequired) return;
            if (root.submittingField && !responseVisible) {
                const field = root.submittingField;
                root.submittingField = null;
                respond(field.text);
                field.clear();
            } else {
                root.status = message;
            }
        }
        onCompleted: result => {
            root.submittingField?.clear();
            root.submittingField = null;
            if (result === PamResult.Success) {
                root.authenticated = true;
                lock.locked = false;
                Qt.callLater(Qt.quit);
            } else {
                root.status = result === PamResult.Failed ? "Incorrect password. Try again." : "Could not unlock. Try again.";
            }
        }
        onError: {
            root.submittingField?.clear();
            root.submittingField = null;
            root.status = "Authentication unavailable. Try again.";
        }
    }

    WlSessionLock {
        id: lock
        WlSessionLockSurface {
            id: screen
            readonly property real factor: Math.min(1, height / 620)
            Rectangle { anchors.fill: parent; color: "#302729" }
            Image {
                anchors.fill: parent
                source: "lock-background.jpg"
                fillMode: Image.PreserveAspectCrop
            }
            Rectangle { anchors.fill: parent; color: "#3928181c" }
            Text {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -232 * screen.factor
                text: Qt.formatDateTime(clock.date, "dddd, MMMM d")
                color: "#fffafa"
                font { family: "Geist"; pixelSize: 17 }
            }
            Text {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -170 * screen.factor
                text: Qt.formatDateTime(clock.date, "HH:mm")
                color: "#fffafa"
                font { family: "Geist"; pixelSize: 82 * screen.factor; weight: Font.DemiBold }
            }
            Image {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 22 * screen.factor
                source: "account-avatar.png"
                width: 76 * screen.factor
                height: width
                fillMode: Image.PreserveAspectFit
            }
            Text {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 82 * screen.factor
                text: Quickshell.env("USER")
                color: "white"
                font { family: "Geist"; pixelSize: 15 }
            }
            PasswordField {
                id: entry
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 130 * screen.factor
                focus: true
                readOnly: !lock.secure || root.authenticated || (pam.active && (!pam.responseRequired || !!root.submittingField))
                placeholderText: readOnly ? "Please wait…" : "Password"
                invalid: !!root.status
                onAccepted: {
                    if (readOnly || !length) return;
                    root.status = "";
                    if (pam.active) {
                        pam.respond(text);
                        clear();
                    } else {
                        root.submittingField = entry;
                        if (!pam.start()) {
                            root.submittingField = null;
                            clear();
                            root.status = "Could not start authentication.";
                        }
                    }
                }
                Keys.onEscapePressed: clear()
            }
            Text {
                anchors.top: entry.bottom
                anchors.topMargin: 10
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.status
                textFormat: Text.PlainText
                color: "#fff3f1"
                font { family: "Geist"; pixelSize: 14 }
            }
        }
    }
}
