import QtQuick
import QtQuick.Controls.Basic

TextField {
    id: field
    property bool secret: true
    property bool invalid: false
    property bool keyHeld: false
    readonly property bool revealed: secret && activeFocus && !readOnly && (eye.pressed || keyHeld)
    width: 266
    height: 44
    leftPadding: 18
    rightPadding: secret ? 48 : 18
    font { family: "Geist"; pixelSize: 15 }
    color: "#fffafa"
    placeholderTextColor: "#e5dbdb"
    selectionColor: "#885f66"
    selectedTextColor: "white"
    echoMode: secret && !revealed ? TextInput.Password : TextInput.Normal
    passwordMaskDelay: 0
    inputMethodHints: secret ? Qt.ImhHiddenText | Qt.ImhNoPredictiveText | Qt.ImhSensitiveData : Qt.ImhNoPredictiveText
    selectByMouse: !secret
    Accessible.name: placeholderText
    onActiveFocusChanged: if (!activeFocus) keyHeld = false
    onTextChanged: if (!length) keyHeld = false
    Keys.onPressed: event => {
        if (event.key === Qt.Key_F2 && secret && length) {
            keyHeld = true;
            event.accepted = true;
        }
        if (secret && (event.matches(StandardKey.Copy) || event.matches(StandardKey.Cut)))
            event.accepted = true;
    }
    Keys.onReleased: event => {
        if (event.key === Qt.Key_F2 && !event.isAutoRepeat) keyHeld = false;
    }
    background: Rectangle {
        radius: 17
        color: "#ce302628"
        border.color: field.invalid ? "#ffaaa3" : field.activeFocus ? "#70fff2ed" : "#30fff2ed"
    }

    Button {
        id: eye
        anchors.right: parent.right
        anchors.rightMargin: 5
        anchors.verticalCenter: parent.verticalCenter
        width: 36
        height: 34
        visible: field.secret
        enabled: !field.readOnly && field.length > 0
        opacity: enabled ? 1 : 0.55
        focusPolicy: Qt.NoFocus
        hoverEnabled: true
        Accessible.name: "Hold to show password"
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        background: Rectangle {
            radius: 12
            color: eye.pressed ? "#30ffffff" : eye.hovered ? "#18ffffff" : "transparent"
        }
        Canvas {
            anchors.centerIn: parent
            width: 22
            height: 22
            property bool open: field.revealed
            onOpenChanged: requestPaint()
            onPaint: {
                const c = getContext("2d");
                c.reset();
                c.clearRect(0, 0, width, height);
                c.strokeStyle = "#fff6f3";
                c.lineWidth = 1.55;
                c.lineCap = "round";
                c.beginPath();
                c.moveTo(2, 11);
                c.bezierCurveTo(7, 2.5, 15, 2.5, 20, 11);
                c.bezierCurveTo(15, 19.5, 7, 19.5, 2, 11);
                c.stroke();
                c.beginPath();
                c.arc(11, 11, 2.7, 0, 2 * Math.PI);
                c.stroke();
                if (open) {
                    c.beginPath();
                    c.moveTo(4, 3);
                    c.lineTo(18, 19);
                    c.stroke();
                }
            }
        }
    }
}
