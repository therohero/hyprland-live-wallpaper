pragma Singleton
import QtQuick
import Quickshell

// Bar colours taken from the live scene: the bar is the dark foreground shore,
// buttons are the near mountains, highlights are the sun (or moon).
Singleton {
    readonly property color seasonTint: SceneState.season === "winter" ? "#8fa8c8" : SceneState.season === "spring" ? "#2f6b4a"
        : SceneState.season === "summer" ? "#1f5a30" : "#8a3b12"

    readonly property color bg: SceneState.mix(SceneState.tone("shore"), seasonTint, 0.2)
    readonly property color surface: SceneState.mix(bg, SceneState.tone("ridges", 2), 0.75)
    readonly property color surfaceHi: SceneState.mix(SceneState.tone("ridges", 1), bg, 0.15)
    readonly property color ridge: SceneState.tone("ridges", 1)
    readonly property color text: "#fdf3e1"
    readonly property color muted: SceneState.mix(text, surface, 0.45)
    readonly property color accent: SceneState.tone("disc")
    readonly property color accent2: SceneState.mix(SceneState.tone("halo", 1), text, 0.25)
    readonly property color alert: "#ff6b7a"
}
