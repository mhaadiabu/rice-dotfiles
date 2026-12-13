import QtQuick

// Colors plus the shared geometry scale. Every surface takes its corner radius
// from here, with tighter corners as you move from panels to cards and rows.
QtObject {
    property bool dark: true

    // Corner radii. Pills use height / 2 instead.
    readonly property int menuRadius: 16
    readonly property int menuInset: 7
    readonly property int rowRadius: menuRadius - menuInset
    readonly property int rowPadding: 12
    readonly property int menuWidth: 312
    readonly property int radiusPanel: 24
    readonly property int radiusCard: radiusPanel - panelPadding
    readonly property int radiusControl: 12
    readonly property int radiusSmall: 8

    // Distance from a panel edge to its content, and between sibling blocks.
    readonly property int panelPadding: 12
    readonly property int gap: 10

    // Distance from the screen edge and the bar to a popover.
    readonly property int popoverSide: 8
    readonly property int popoverTop: 6

    readonly property color surface: dark ? "#c6242124" : "#d8faf9f9"
    readonly property color card: dark ? "#d4383437" : "#eeebeb"
    readonly property color tile: dark ? "#0effffff" : "#0e192943"
    readonly property color hover: dark ? "#19ffffff" : "#1d192943"
    readonly property color selected: dark ? "#24ffffff" : "#29264877"
    readonly property color line: dark ? "#38ffffff" : "#29253348"
    readonly property color outline: dark ? "#726c70" : "#838e9e"
    readonly property color ink: dark ? "#fffdfd" : "#17202d"
    readonly property color secondary: dark ? "#cecbcf" : "#394656"
    readonly property color muted: dark ? "#c9c5c9" : "#515c6b"
    readonly property color accent: dark ? "#95636c" : "#80525c"
    readonly property color inverseInk: dark ? "#17202d" : "#ffffff"
    readonly property color error: dark ? "#ff9d95" : "#a52b24"
    readonly property color scrim: dark ? "#60000000" : "#36222d40"
    readonly property color dock: dark ? "#bc392e31" : "#dfedf0f5"
}
