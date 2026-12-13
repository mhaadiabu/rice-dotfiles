import QtQuick
import QtQuick.Layouts

Rectangle {
    required property RiceTheme theme
    Layout.fillWidth: true
    Layout.leftMargin: 10
    Layout.rightMargin: 10
    Layout.topMargin: 5
    Layout.bottomMargin: 5
    implicitHeight: 1
    color: theme.line
}
