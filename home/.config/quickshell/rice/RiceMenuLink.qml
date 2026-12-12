import QtQuick
import QtQuick.Controls.Basic

Button {
    id: link
    required property RiceTheme theme
    required property string face
    property bool back: false
    implicitHeight: 30
    horizontalPadding: 8
    hoverEnabled: true
    Accessible.name: back ? "Back to Control Center" : text
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    background: Rectangle {
        radius: link.theme.radiusControl
        color: link.hovered || link.visualFocus ? link.theme.hover : "transparent"
    }
    contentItem: Text {
        text: link.back ? "‹   " + link.text : link.text + "   ›"
        verticalAlignment: Text.AlignVCenter
        color: link.back ? link.theme.ink : link.theme.secondary
        font { family: link.face; pixelSize: link.back ? 15 : 13; weight: Font.Medium }
    }
}
