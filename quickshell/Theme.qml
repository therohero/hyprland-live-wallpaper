pragma Singleton
import QtQuick

QtObject {
    // Surfaces
    readonly property color bg: "#0d0f16"
    readonly property color surface: "#161a26"
    readonly property color surfaceHi: "#222840"
    readonly property color border: "#2a3050"

    // Text
    readonly property color text: "#c8d3f5"
    readonly property color muted: "#5b6496"

    // Accents
    readonly property color accent: "#7aa2f7"
    readonly property color accent2: "#bb9af7"
    readonly property color green: "#9ece6a"
    readonly property color yellow: "#e0af68"
    readonly property color red: "#f7768e"

    // Sizes
    readonly property int barHeight: 36
    readonly property int radius: 12
    readonly property int fontSize: 12
    readonly property int gap: 8

    // Motion (ms)
    readonly property int animFast: 150
    readonly property int animMed: 280
    readonly property int animSlow: 420

    // Opened when you click the Bluetooth pill. Change to your manager.
    readonly property string bluetoothManager: "blueman-manager"

    // Requires a Nerd Font installed (e.g. ttf-jetbrains-mono-nerd)
    readonly property string fontFamily: "JetBrainsMono Nerd Font"
}
