import Quickshell
import Quickshell.Wayland
import QtQuick

// The whole desktop is one background window: scene, then icons, then the hover spots.
// One window means nothing can end up stacked in the wrong order.
PanelWindow {
    screen: Quickshell.screens[0]
    color: "#14163a"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "desktop"

    Scene { anchors.fill: parent }
    Ambience {}

    DesktopIcons {
        anchors.fill: parent
        anchors.bottomMargin: Theme.barHeight - Theme.gap
    }

    RamInfo {
        x: 150
        y: 465
    }

    // the fourth pine from the left
    LyricsTree {
        x: 190
        y: 690
    }

    MusicStar {
        x: 1640 - width / 2
        y: 150 - height / 2
    }
}
