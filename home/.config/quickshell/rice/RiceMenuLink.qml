import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Button {
    id: link
    required property RiceTheme theme
    required property string face
    property bool back: false
    property bool active: false
    property bool forward: !back
    property string glyph: ""
    property string detail: ""
    Layout.fillWidth: true
    implicitHeight: 34
    horizontalPadding: theme.rowPadding
    hoverEnabled: true
    Accessible.name: back ? "Back to Control Center" : text + (detail ? ", " + detail : "")
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    background: Rectangle {
        radius: link.theme.rowRadius
        color: link.hovered || link.visualFocus ? link.theme.hover : "transparent"
    }
    contentItem: RowLayout {
        spacing: 12
        opacity: link.enabled ? 1 : 0.52
        RiceBarGlyph {
            visible: link.back || link.glyph !== ""
            glyph: link.back ? "back" : link.glyph
            ink: link.theme.secondary
        }
        Text {
            text: link.text
            textFormat: Text.PlainText
            Layout.fillWidth: true
            color: link.theme.ink
            elide: Text.ElideRight
            font { family: link.face; pixelSize: 13; weight: Font.Medium }
        }
        Text {
            visible: text.length > 0
            Layout.maximumWidth: link.availableWidth * 0.46
            text: link.detail
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: link.theme.muted
            font { family: link.face; pixelSize: 12 }
        }
        RiceBarGlyph {
            visible: link.forward
            glyph: "forward"
            ink: link.theme.muted
        }
    }
}
