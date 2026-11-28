import QtQuick
import QtQuick.Shapes
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire

// The biggest star pulses with the music. Click: play / pause.
// Hover: a box with track, artist, back / forward buttons and the playing time.
Item {
    id: star
    width: 90
    height: 90

    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
    readonly property bool playing: player !== null && player.isPlaying
    readonly property var sink: Pipewire.defaultAudioSink
    property real level: 0

    PwObjectTracker { objects: [star.sink] }
    PwNodePeakMonitor {
        id: monitor
        node: star.sink
        enabled: star.playing && !SceneState.covered
    }

    // Two-step easing, once per screen frame: "envelope" catches the beats and sinks
    // slowly, "level" glides after it, so the star never jumps.
    property real envelope: 0
    FrameAnimation {
        running: !SceneState.covered && (star.playing || star.level > 0.001 || star.envelope > 0.001)
        onTriggered: {
            const dt = Math.min(frameTime, 0.1);
            star.envelope = Math.max(star.playing ? monitor.peak : 0, star.envelope * Math.exp(-dt / 0.45));
            star.level += (star.envelope - star.level) * (1 - Math.exp(-dt / 0.2));
        }
    }

    Shape {
        id: shape
        // the path is drawn around (0, 0): pin that point to the middle
        x: star.width / 2
        y: star.height / 2
        // no cap: grows with the square of the loudness, so loud beats get really big
        readonly property real s: 9 * (1 + 6 * star.level * star.level)
        readonly property real k: s * 0.2
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillColor: star.playing ? "#ffe9a8" : "#fdf3e1"
            startX: 0
            startY: -shape.s
            PathLine { x: shape.k; y: -shape.k }
            PathLine { x: shape.s; y: 0 }
            PathLine { x: shape.k; y: shape.k }
            PathLine { x: 0; y: shape.s }
            PathLine { x: -shape.k; y: shape.k }
            PathLine { x: -shape.s; y: 0 }
            PathLine { x: -shape.k; y: -shape.k }
            PathLine { x: 0; y: -shape.s }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: if (star.player) star.player.togglePlaying()
    }

    // stays open while the pointer travels from the star to the box
    readonly property bool wanted: area.containsMouse || over.hovered
    property bool open: false
    onWantedChanged: {
        if (wanted) {
            closing.stop();
            open = true;
        } else {
            closing.restart();
        }
    }
    Timer {
        id: closing
        interval: 300
        onTriggered: star.open = false
    }

    // playing time, only read while the box is open
    readonly property real length: player && player.lengthSupported ? player.length : 0
    property real position: 0
    Timer {
        interval: 500
        running: star.open && star.length > 0
        repeat: true
        triggeredOnStart: true
        onTriggered: star.position = star.player.position
    }
    function clockText(seconds) {
        const t = Math.max(0, Math.floor(seconds));
        const h = Math.floor(t / 3600), m = Math.floor(t / 60) % 60, s = t % 60;
        return (h > 0 ? h + ":" + String(m).padStart(2, "0") : m) + ":" + String(s).padStart(2, "0");
    }

    component TimeText: Text {
        color: "#b4b4bc"
        font.family: Theme.fontFamily
        font.pixelSize: 11
        anchors.verticalCenter: parent.verticalCenter
    }

    // round back / forward button; direction -1 points left, 1 points right
    component SkipButton: Rectangle {
        id: button
        required property int direction
        property bool usable: false
        signal pressed()

        width: 36
        height: 36
        radius: 18
        color: usable && press.containsMouse ? BarStyle.surfaceHi : BarStyle.surface

        Shape {
            anchors.centerIn: parent
            width: 14
            height: 12
            preferredRendererType: Shape.CurveRenderer
            transform: Scale { origin.x: 7; xScale: button.direction }
            ShapePath {
                strokeWidth: -1
                fillColor: button.usable ? BarStyle.text : BarStyle.muted
                PathSvg { path: "M0 0 L7 6 L0 12 Z M7 0 L14 6 L7 12 Z" }
            }
        }
        MouseArea {
            id: press
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: button.usable ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: if (button.usable) button.pressed()
        }
    }

    Item {
        visible: star.open
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.bottom
        width: card.width
        height: card.height + 6

        HoverHandler { id: over }

        Rectangle {
            id: card
            y: 6
            width: 320
            // upper part: buttons and names; below it the time bar, if the length is known
            readonly property real upper: Math.max(64, names.height + 24)
            height: upper + (star.length > 0 ? 22 : 0)
            radius: 18
            color: BarStyle.bg
            border.color: BarStyle.ridge
            border.width: 2

            SkipButton {
                direction: -1
                anchors.left: parent.left
                anchors.leftMargin: 14
                y: (card.upper - height) / 2
                usable: star.player !== null && star.player.canGoPrevious
                onPressed: star.player.previous()
            }

            Column {
                id: names
                anchors.horizontalCenter: parent.horizontalCenter
                y: (card.upper - height) / 2
                width: card.width - 120
                spacing: 3

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    color: "#ffffff"
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                    font.bold: true
                    text: star.player && star.player.trackTitle ? star.player.trackTitle : "Nothing playing"
                }
                Text {
                    width: parent.width
                    visible: text !== ""
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    color: "#b4b4bc"
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    text: star.player && star.player.trackTitle ? (star.player.trackArtist || "") : ""
                }
            }

            SkipButton {
                direction: 1
                anchors.right: parent.right
                anchors.rightMargin: 14
                y: (card.upper - height) / 2
                usable: star.player !== null && star.player.canGoNext
                onPressed: star.player.next()
            }

            Item {
                visible: star.length > 0
                x: 18
                y: card.upper - 6
                width: card.width - 36
                height: 16

                TimeText {
                    id: elapsed
                    anchors.left: parent.left
                    text: star.clockText(Math.min(star.position, star.length))
                }
                TimeText {
                    id: total
                    anchors.right: parent.right
                    text: star.clockText(star.length)
                }
                Rectangle {
                    anchors.left: elapsed.right
                    anchors.right: total.left
                    anchors.margins: 10
                    anchors.verticalCenter: parent.verticalCenter
                    height: 6
                    radius: 3
                    color: BarStyle.surfaceHi

                    Rectangle {
                        readonly property real done: star.length > 0 ? Math.min(1, star.position / star.length) : 0
                        visible: done > 0
                        width: Math.max(height, parent.width * done)
                        height: parent.height
                        radius: 3
                        color: BarStyle.accent
                    }
                }
            }
        }
    }
}
