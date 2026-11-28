import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.SystemTray
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes

PanelWindow {
    id: bar

    signal powerClicked()
    // set by the shell while the weather menu or city picker is open
    property bool menuOpen: false
    signal cityClicked()
    signal weatherClicked(real centerX)

    // Drives the slide-up entrance animation
    property bool shown: false
    Component.onCompleted: shown = true

    anchors {
        bottom: true
        left: true
        right: true
    }
    implicitHeight: Theme.barHeight
    // Hyprland adds gaps_out on top of the reserved zone, so reserving
    // barHeight - gap makes windows sit flush against the bar's top edge.
    exclusiveZone: Theme.barHeight - Theme.gap
    color: "transparent"

    // ---------- Data ----------

    readonly property var sink: Pipewire.defaultAudioSink
    PwObjectTracker {
        objects: [bar.sink]
    }
    readonly property real volume: sink && sink.audio ? sink.audio.volume : 0
    readonly property bool muted: sink && sink.audio ? sink.audio.muted : false

    function setVolume(v) {
        if (sink && sink.audio)
            sink.audio.volume = Math.max(0, Math.min(1, v))
    }
    function toggleMute() {
        if (sink && sink.audio)
            sink.audio.muted = !sink.audio.muted
    }

    property string ssid: ""
    Process {
        id: netProc
        command: ["sh", "-c", "nmcli -t -f ACTIVE,SSID dev wifi | grep '^yes' | cut -d: -f2"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: bar.ssid = this.text.trim()
        }
    }
    Timer {
        interval: 10000
        running: true
        repeat: true
        onTriggered: netProc.running = true
    }

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    // ---------- Reusable pill ----------
    component Pill: Rectangle {
        id: pill

        default property alias content: inner.data
        property bool clickable: false
        readonly property bool hovered: area.containsMouse

        signal clicked()
        signal wheelMoved(int delta)

        implicitHeight: 26
        implicitWidth: inner.implicitWidth + 20
        radius: height / 2
        color: hovered && clickable ? BarStyle.surfaceHi : BarStyle.surface
        scale: area.pressed && clickable ? 0.94 : 1

        Behavior on color {
            ColorAnimation { duration: Theme.animFast }
        }
        Behavior on scale {
            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
        }

        // Background hit area sits below the content so child MouseAreas still work
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: pill.clickable ? Qt.LeftButton : Qt.NoButton
            onClicked: pill.clicked()
            onWheel: wheel => pill.wheelMoved(wheel.angleDelta.y)
        }

        RowLayout {
            id: inner
            anchors.centerIn: parent
            spacing: 6
        }
    }

    // ---------- Hover cards ----------
    HoverPopup {
        id: weatherCard
        target: weatherPill
        targetHovered: weatherPill.hovered
        busy: rainSlider.dragging
        blocked: bar.menuOpen

        LevelColumn {
            id: rainSlider
            value: RainState.intensity
            fill: RainState.enabled ? BarStyle.accent : BarStyle.muted
            onMoved: v => RainState.intensity = v

            // city, written bottom to top; click to change it
            Item {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 16
                implicitHeight: Math.min(cityName.implicitWidth, 90)
                Text {
                    id: cityName
                    anchors.centerIn: parent
                    width: parent.height
                    rotation: -90
                    text: RainState.city
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignHCenter
                    color: cityArea.containsMouse ? BarStyle.accent : BarStyle.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }
                MouseArea {
                    id: cityArea
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bar.cityClicked()
                }
            }
        }
    }

    HoverPopup {
        target: volumePill
        targetHovered: volumePill.hovered
        busy: volumeSlider.dragging

        LevelColumn {
            id: volumeSlider
            value: bar.volume
            fill: bar.muted ? BarStyle.muted : BarStyle.accent
            onMoved: v => bar.setVolume(v)
        }
    }

    // Percentage above an upright slider; anything added goes underneath
    component LevelColumn: ColumnLayout {
        id: level
        property real value: 0
        property color fill: BarStyle.accent
        readonly property bool dragging: upright.dragging
        signal moved(real v)
        spacing: 10

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: Math.round(level.value * 100) + "%"
            color: BarStyle.text
            font.family: Theme.fontFamily
            font.pixelSize: 11
        }
        Slider {
            id: upright
            vertical: true
            implicitWidth: 16
            implicitHeight: 110
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: 4
            value: level.value
            fill: level.fill
            onMoved: v => level.moved(v)
        }
    }

    // Click, drag or scroll. Vertical sliders fill from the bottom up.
    component Slider: Item {
        id: sl
        property real value: 0
        property color fill: BarStyle.accent
        property bool vertical: false
        readonly property bool dragging: slArea.pressed
        signal moved(real v)

        implicitHeight: 16

        function set(v) { moved(Math.max(0, Math.min(1, v))); }
        function pick(mouse) { set(vertical ? 1 - mouse.y / height : mouse.x / width); }

        Rectangle {   // track
            anchors.centerIn: parent
            width: sl.vertical ? 4 : sl.width
            height: sl.vertical ? sl.height : 4
            radius: 2
            color: BarStyle.surfaceHi
            Rectangle {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                width: sl.vertical ? parent.width : parent.width * sl.value
                height: sl.vertical ? parent.height * sl.value : parent.height
                radius: 2
                color: sl.fill
            }
        }
        Rectangle {   // handle
            x: sl.vertical ? (sl.width - width) / 2 : sl.width * sl.value - width / 2
            y: sl.vertical ? sl.height * (1 - sl.value) - height / 2 : (sl.height - height) / 2
            width: 10
            height: 10
            radius: 5
            color: BarStyle.text
        }
        MouseArea {
            id: slArea
            anchors.fill: parent
            onPressed: mouse => sl.pick(mouse)
            onPositionChanged: mouse => { if (pressed) sl.pick(mouse); }
            onWheel: wheel => sl.set(sl.value + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))
        }
    }

    // ---------- Body (flat, full width) ----------
    Rectangle {
        id: body
        anchors.fill: parent
        color: BarStyle.bg
        opacity: bar.shown ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: Theme.animMed }
        }

        transform: Translate {
            y: bar.shown ? 0 : bar.height
            Behavior on y {
                NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutBack }
            }
        }

        // A small mountain ridge along the top edge
        Shape {
            width: parent.width
            height: 5
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillColor: BarStyle.ridge
                PathPolyline {
                    path: {
                        const peaks = [3, 1, 4, 2, 5, 2, 3, 1, 4, 2];
                        const p = [Qt.point(0, 0)];
                        for (let i = 0, x = 0; x <= body.width; i++, x += 24)
                            p.push(Qt.point(x, i % 2 ? 1 : peaks[(i / 2) % peaks.length]));
                        p.push(Qt.point(body.width, 0), Qt.point(0, 0));
                        return p;
                    }
                }
            }
        }

        // Clock: date and time together, centered on the whole bar
        Pill {
            anchors.centerIn: parent

            Text {
                text: "\uf017"
                color: BarStyle.accent
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
            }
            Text {
                text: Qt.formatDateTime(clock.date, "ddd d MMM  HH:mm:ss")
                color: BarStyle.text
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 8

            // Power (leftmost)
            Pill {
                id: powerPill
                clickable: true
                onClicked: bar.powerClicked()

                Text {
                    text: "\uf011"
                    color: BarStyle.alert
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    rotation: powerPill.hovered ? 90 : 0
                    Behavior on rotation {
                        NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutBack }
                    }
                }
            }

            // Workspaces
            Pill {
                Repeater {
                    model: Hyprland.workspaces.values

                    delegate: Text {
                        id: dot
                        required property var modelData

                        visible: modelData.id > 0
                        text: "\uf111"
                        color: modelData.active ? BarStyle.accent : BarStyle.muted
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        scale: modelData.active ? 1.4 : (dotArea.containsMouse ? 1.2 : 1)

                        Behavior on scale {
                            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutBack }
                        }
                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        MouseArea {
                            id: dotArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: Hyprland.dispatch("workspace " + dot.modelData.id)
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }

            // System tray
            Repeater {
                model: SystemTray.items.values

                delegate: Image {
                    id: trayIcon
                    required property var modelData

                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                    sourceSize: Qt.size(16, 16)
                    source: modelData.icon
                    scale: trayArea.containsMouse ? 1.2 : 1

                    Behavior on scale {
                        NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutBack }
                    }

                    MouseArea {
                        id: trayArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: trayIcon.modelData.activate()
                    }
                }
            }

            // Bluetooth status (click opens the Bluetooth manager)
            Pill {
                id: btPill
                clickable: true
                onClicked: Quickshell.execDetached([Theme.bluetoothManager])

                Text {
                    text: "\uf293"
                    color: SystemStats.btDevice !== "" ? BarStyle.accent
                         : (SystemStats.btPowered ? BarStyle.text : BarStyle.muted)
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }
                Text {
                    text: SystemStats.btDevice !== "" ? SystemStats.btDevice
                         : (SystemStats.btPowered ? "on" : "off")
                    color: SystemStats.btPowered ? BarStyle.text : BarStyle.muted
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    elide: Text.ElideRight
                    Layout.maximumWidth: 120
                }
            }

            // Network (hidden when not on Wi-Fi)
            Pill {
                visible: bar.ssid !== ""

                Text {
                    text: "\uf1eb"
                    color: BarStyle.accent
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }
                Text {
                    text: bar.ssid
                    color: BarStyle.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    elide: Text.ElideRight
                    Layout.maximumWidth: 140
                }
            }

            // CPU (turns red above 80%)
            Pill {
                Text {
                    text: "\uf2db"
                    color: SystemStats.cpu > SystemStats.alertThreshold ? BarStyle.alert : BarStyle.accent
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }
                }
                Text {
                    text: Math.round(SystemStats.cpu) + "%"
                    color: SystemStats.cpu > SystemStats.alertThreshold ? BarStyle.alert : BarStyle.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }
                }
            }

            // RAM
            Pill {
                Text {
                    text: "󰍛"
                    color: BarStyle.accent2
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }
                Text {
                    text: SystemStats.ramUsedGb.toFixed(1) + " GB"
                    color: BarStyle.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }
            }

            // Weather: icon only. Click for the weather menu; hover for city and rain intensity.
            Pill {
                id: weatherPill
                implicitWidth: 36
                clickable: true
                onClicked: bar.weatherClicked(weatherPill.mapToItem(null, weatherPill.width / 2, 0).x)
                onWheelMoved: delta => RainState.intensity = Math.max(0, Math.min(1,
                    RainState.intensity + (delta > 0 ? 0.05 : -0.05)))

                Text {
                    text: ({ rain: "󰖗", thunder: "", snow: "", cloudy: "" })[RainState.condition] ?? ""
                    color: !RainState.enabled ? BarStyle.muted
                         : (RainState.apiRaining ? BarStyle.accent : BarStyle.text)
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }
                }
            }

            // Volume: icon only. Click to mute, scroll to adjust, hover for the slider.
            Pill {
                id: volumePill
                implicitWidth: 36
                clickable: true
                onClicked: bar.toggleMute()
                onWheelMoved: delta => bar.setVolume(bar.volume + (delta > 0 ? 0.05 : -0.05))

                Text {
                    text: bar.muted || bar.volume === 0 ? "" : ""
                    color: bar.muted ? BarStyle.muted : BarStyle.accent
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }
            }

            // Battery (hidden on machines without one). Pulses when low.
            Pill {
                visible: UPower.displayDevice.percentage > 0

                Text {
                    id: batIcon
                    readonly property real level: UPower.displayDevice.percentage
                    text: level > 0.75 ? "\uf240" : level > 0.5 ? "\uf241" : level > 0.25 ? "\uf242" : "\uf243"
                    color: level < 0.2 ? BarStyle.alert : BarStyle.accent
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize

                    SequentialAnimation on opacity {
                        running: batIcon.level > 0 && batIcon.level < 0.2
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.3; duration: 600; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1; duration: 600; easing.type: Easing.InOutSine }
                    }
                }
                Text {
                    text: Math.round(UPower.displayDevice.percentage * 100) + "%"
                    color: BarStyle.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }
            }
        }
    }
}
