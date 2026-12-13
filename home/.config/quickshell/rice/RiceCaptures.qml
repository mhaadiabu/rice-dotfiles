import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: deck
    required property RiceTheme theme
    required property bool quiet
    required property Component cardDelegate
    required property int bannerOffset
    signal screenshotSaved()
    readonly property bool expanded: hover.hovered
    readonly property int cardHeight: 100
    readonly property int step: expanded ? cardHeight + 7 : 8

    anchors { top: true; right: true }
    margins { top: theme.popoverTop + bannerOffset; right: theme.popoverSide }
    exclusiveZone: 0
    WlrLayershell.namespace: "rice-captures"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"
    visible: captures.count > 0
    implicitHeight: cardHeight + Math.max(0, captures.count - 1) * step
    mask: Region { item: stack; radius: deck.theme.menuRadius }
    // Keep the gaps clear as cards fan out and follow the swipe.
    function cardAt(index) {
        return index < cards.count ? cards.itemAt(index) : null;
    }
    BackgroundEffect.blurRegion: Region {
        Region { item: deck.cardAt(0)?.surface ?? null; radius: deck.theme.menuRadius }
        Region { item: deck.cardAt(1)?.surface ?? null; radius: deck.theme.menuRadius }
        Region { item: deck.cardAt(2)?.surface ?? null; radius: deck.theme.menuRadius }
    }
    onQuietChanged: if (quiet) captures.clear()

    function remove(index) {
        if (index >= 0 && index < captures.count) captures.remove(index);
    }

    ListModel { id: captures }
    Process {
        id: watcher
        command: ["python3", Quickshell.shellPath("capture-watch.py")]
        running: true
        stdout: SplitParser {
            onRead: line => {
                if (deck.quiet) return;
                const capture = JSON.parse(line);
                if (!capture.video) deck.screenshotSaved();
                for (let i = captures.count - 1; i >= 0; --i)
                    if (captures.get(i).path === capture.path) captures.remove(i);
                captures.insert(0, capture);
                if (captures.count > 3) captures.remove(3);
            }
        }
    }

    Item {
        id: stack
        anchors.fill: parent
        HoverHandler { id: hover; blocking: false }
        Repeater {
            id: cards
            model: captures
            delegate: deck.cardDelegate
        }
    }
}
