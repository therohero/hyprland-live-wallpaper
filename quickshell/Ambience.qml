import QtQuick
import QtMultimedia
import Quickshell.Services.Mpris

// Rain and thunder. Heard only while not a single window is on screen (and no
// music is playing); the moment that changes, everything stops.
Item {
    id: root

    readonly property bool music: Mpris.players.values.some(p => p.isPlaying)
    readonly property bool audible: SceneState.empty && RainState.sound && !music
    readonly property bool raining: RainState.forced || (RainState.enabled
        && (RainState.condition === "rain" || RainState.condition === "thunder"))

    // fades in gently, cuts off at once
    property real gate: 0
    onAudibleChanged: {
        if (audible) {
            fadeIn.restart();
        } else {
            fadeIn.stop();
            gate = 0;
            thunderDelay.stop();
            thunder.stop();
        }
    }
    NumberAnimation { id: fadeIn; target: root; property: "gate"; to: 1; duration: 1500 }

    component Loop: SoundEffect {
        id: loop
        property real level: 0
        Behavior on level { NumberAnimation { duration: 2000 } }
        readonly property bool wanted: root.audible && level > 0.001
        loops: SoundEffect.Infinite
        volume: level * root.gate
        function sync() {
            if (!wanted)
                stop();
            else if (status === SoundEffect.Ready && !playing)
                play();
        }
        onWantedChanged: sync()
        onStatusChanged: sync()
    }

    Loop {
        source: Qt.resolvedUrl("sounds/rain.wav")
        level: root.raining ? 0.15 + 0.35 * RainState.intensity : 0
    }

    SoundEffect {
        id: thunder
        source: Qt.resolvedUrl("sounds/thunder.wav")
        volume: 0.6
    }
    Timer {
        id: thunderDelay
        onTriggered: if (root.audible) thunder.play()
    }
    Connections {
        target: SceneState
        function onStruck() {
            if (!root.audible || !RainState.enabled)
                return;
            // the sound arrives a moment after the light
            thunderDelay.interval = 400 + Math.random() * 1800;
            thunderDelay.restart();
        }
    }
}
