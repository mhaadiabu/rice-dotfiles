import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell.Io

RiceMenuSurface {
    id: panel
    required property RiceTheme theme
    required property string face
    required property JsonAdapter options
    signal back()
    signal wallpaper()
    implicitWidth: 368
    implicitHeight: body.implicitHeight + theme.panelPadding * 2
    radius: theme.radiusPanel
    color: theme.surface
    border.color: theme.line
    MouseArea { anchors.fill: parent }

    component Setting: Button {
        id: row
        required property string keyName
        Layout.fillWidth: true
        implicitHeight: 38
        horizontalPadding: 12
        hoverEnabled: true
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        readonly property bool active: panel.options[keyName]
        Accessible.role: Accessible.CheckBox
        Accessible.checked: active
        onClicked: panel.options[keyName] = !active
        background: Rectangle {
            radius: panel.theme.radiusControl
            color: row.hovered || row.visualFocus ? panel.theme.hover : "transparent"
        }
        contentItem: RowLayout {
            Text {
                Layout.fillWidth: true
                text: row.text
                color: panel.theme.ink
                font { family: panel.face; pixelSize: 13 }
            }
            Rectangle {
                implicitWidth: 32
                implicitHeight: 19
                radius: 10
                color: row.active ? panel.theme.accent : panel.theme.outline
                Rectangle {
                    x: row.active ? 15 : 2
                    y: 2
                    width: 15
                    height: 15
                    radius: 8
                    color: "white"
                    Behavior on x {
                        enabled: panel.motionEnabled
                        NumberAnimation { duration: 125; easing.type: Easing.OutCubic }
                    }
                }
            }
        }
    }

    ColumnLayout {
        id: body
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: panel.theme.panelPadding }
        spacing: 8
        RiceMenuLink { text: "Desktop settings"; back: true; theme: panel.theme; face: panel.face; onClicked: panel.back() }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: rows.implicitHeight + 8
            color: panel.theme.tile
            radius: panel.theme.radiusCard
            ColumnLayout {
                id: rows
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 4 }
                spacing: 0
                Setting { text: "Focused window title"; keyName: "windowTitle" }
                Setting { text: "CPU and memory"; keyName: "stats" }
                Setting { text: "Battery percentage"; keyName: "batteryPercent" }
                Setting { text: "24-hour clock"; keyName: "use24Hour" }
                Setting { text: "Date in menu bar"; keyName: "showDate" }
                Setting { text: "Notification banners"; keyName: "banners" }
                Setting { text: "Reduce motion"; keyName: "reduceMotion" }
            }
        }
        RiceMenuLink { text: "Wallpaper"; theme: panel.theme; face: panel.face; onClicked: panel.wallpaper() }
    }
}
