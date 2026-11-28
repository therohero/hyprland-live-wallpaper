pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Shared inputs of the animated wallpaper: clock, season, CPU choppiness, "is it covered?"
Singleton {
    id: root

    // ---- debug overrides (qs ipc call scene ...) ----
    property real forcedHour: -1      // 0..24, -1 = real clock
    property string forcedSeason: ""
    property real forcedCpu: -1       // 0..1
    property real forcedRam: -1       // percent
    property real forcedWind: -1      // 0..1

    // ---- wind: 0 still .. 1 storm (45 km/h and up), from the live weather ----
    readonly property real windNow: forcedWind >= 0 ? forcedWind : Math.min(1, RainState.windSpeed / 45)
    property real windiness: windNow
    Behavior on windiness { NumberAnimation { duration: 3000 } }
    property real windPhase: 0        // runs faster the harder it blows

    property bool empty: false        // not a single window on screen
    signal struck()                   // lightning, for the thunder

    // ---- animation clock: only advances while the desktop can be seen ----
    property bool covered: false
    property real t: 0                // seconds
    property real wavePhase: 0        // advances faster when the CPU is busy
    property real chop: 0             // 0 calm .. 1 storm

    Timer {
        interval: 33
        running: !root.covered
        repeat: true
        onTriggered: {
            const target = root.forcedCpu >= 0 ? root.forcedCpu : Math.pow(SystemStats.cpu / 100, 0.7);
            root.chop += (target - root.chop) * 0.03;
            root.t += 0.033;
            root.windPhase += 0.033 * (0.5 + 5 * root.windiness);
            root.wavePhase += 0.033 * (0.8 + 5 * root.chop);
        }
    }

    // RAM use, eased so the snow slides. SmoothedAnimation keeps its speed when the
    // target changes mid-way instead of stopping and starting again.
    readonly property real ramNow: Math.round((forcedRam >= 0 ? forcedRam : SystemStats.ramPercent) * 2) / 2
    property real ram: ramNow
    Behavior on ram { SmoothedAnimation { velocity: -1; duration: 1800 } }

    // ---- time of day ----
    property real now: Date.now() / 1000
    Timer {
        interval: 20000
        running: true
        repeat: true
        onTriggered: root.now = Date.now() / 1000
    }

    function midnight() {
        const d = new Date(root.now * 1000);
        d.setHours(0, 0, 0, 0);
        return d.getTime() / 1000;
    }
    // Sunrise/sunset from the weather API; 07:00 / 19:00 until it has answered.
    // Shifted by whole days so a stale value still refers to "today".
    function today(value, fallbackHour) {
        if (value <= 0)
            return midnight() + fallbackHour * 3600;
        return value + Math.round((midnight() + fallbackHour * 3600 - value) / 86400) * 86400;
    }
    readonly property real rise: today(RainState.sunrise, 7)
    readonly property real set: today(RainState.sunset, 19)
    readonly property real clock: forcedHour >= 0 ? midnight() + forcedHour * 3600 : now

    // ---- colours, shared by the scene and the bar ----
    readonly property var palettes: ({
        night: { sky: ["#070a1c", "#0a0f26", "#0e1531", "#121b3c", "#172247", "#1c2a52", "#22325d", "#293b68", "#314673"],
                 ridges: ["#27345c", "#1d2749", "#151c37"], water: ["#233259", "#1a2646", "#131c37"],
                 shore: "#070914", disc: "#e8ecf7", halo: ["#33426e", "#4a5b8a"] },
        dawn:  { sky: ["#243056", "#35406b", "#4d4f7e", "#6c5d8a", "#8f6c92", "#b47c94", "#d58f92", "#eda592", "#f9c198"],
                 ridges: ["#97708f", "#6f5478", "#483a5c"], water: ["#75597d", "#524468", "#3a3256"],
                 shore: "#15112a", disc: "#ffe2a8", halo: ["#e69a92", "#f6b995"] },
        day:   { sky: ["#3f7fc4", "#4b8ccd", "#589ad5", "#66a8dc", "#76b5e2", "#88c2e7", "#9dceeb", "#b5daee", "#cfe7f1"],
                 ridges: ["#7d9cc0", "#5a7aa3", "#3f5b82"], water: ["#6f9cc4", "#4f7fae", "#3d6a99"],
                 shore: "#1c3040", disc: "#fff3b0", halo: ["#b9dcef", "#e2efd8"] },
        dusk:  { sky: ["#14163a", "#1f1d4a", "#332459", "#4e2a66", "#72316c", "#9a3b6b", "#c14c64", "#df665c", "#f08a5d"],
                 ridges: ["#9c4570", "#6d3266", "#432555"], water: ["#5a2d60", "#432758", "#2d1f4e"],
                 shore: "#0e0b22", disc: "#ffd08a", halo: ["#c8506a", "#e9735f"] }
    })

    function mix(a, b, f) {
        const ca = Qt.color(a), cb = Qt.color(b);
        return Qt.rgba(ca.r + (cb.r - ca.r) * f, ca.g + (cb.g - ca.g) * f, ca.b + (cb.b - ca.b) * f, 1);
    }

    // Which two palettes we are between right now
    readonly property var blend: {
        const c = root.clock, r = root.rise, s = root.set;
        const keys = [[r - 3600, "night"], [r, "dawn"], [r + 5400, "day"], [s - 5400, "day"], [s, "dusk"], [s + 3600, "night"]];
        if (c <= keys[0][0] || c >= keys[5][0])
            return { a: "night", b: "night", f: 0 };
        let i = 0;
        while (c > keys[i + 1][0])
            i++;
        return { a: keys[i][1], b: keys[i + 1][1], f: (c - keys[i][0]) / (keys[i + 1][0] - keys[i][0]) };
    }
    function tone(key, index) {
        const a = palettes[blend.a][key], b = palettes[blend.b][key];
        return index === undefined ? mix(a, b, blend.f) : mix(a[index], b[index], blend.f);
    }

    // ---- season (flipped south of the equator) ----
    readonly property string season: {
        if (forcedSeason !== "")
            return forcedSeason;
        let m = new Date(root.now * 1000).getMonth();
        if (RainState.lat < 0)
            m = (m + 6) % 12;
        return m <= 1 || m === 11 ? "winter" : m <= 4 ? "spring" : m <= 7 ? "summer" : "autumn";
    }

    // ---- pause when windows cover the desktop ----
    function updateCovered(text) {
        try {
            const parts = text.split("@@@");
            const mon = JSON.parse(parts[0])[0];
            const visible = [mon.activeWorkspace.id, mon.specialWorkspace.id].filter(id => id !== 0);
            const wins = JSON.parse(parts[1]).filter(c => c.mapped && !c.hidden && visible.indexOf(c.workspace.id) >= 0);
            const nx = 32, ny = 18;
            let hit = 0;
            for (let i = 0; i < nx; i++) {
                for (let j = 0; j < ny; j++) {
                    const x = mon.x + (i + 0.5) * mon.width / mon.scale / nx;
                    const y = mon.y + (j + 0.5) * mon.height / mon.scale / ny;
                    if (wins.some(c => x >= c.at[0] && x < c.at[0] + c.size[0] && y >= c.at[1] && y < c.at[1] + c.size[1]))
                        hit++;
                }
            }
            root.covered = hit / (nx * ny) > 0.8;
            root.empty = wins.length === 0;
        } catch (e) {
            root.covered = false;
            root.empty = false;
        }
    }

    Process {
        id: probe
        command: ["sh", "-c", "hyprctl monitors -j; echo @@@; hyprctl clients -j"]
        stdout: StdioCollector {
            onStreamFinished: root.updateCovered(text)
        }
    }
    Timer {
        id: soon
        interval: 150
        onTriggered: probe.running = true
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) { soon.restart(); }
    }
    Timer {
        interval: 2000    // catches floating windows being dragged or resized
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: probe.running = true
    }

    IpcHandler {
        target: "scene"
        function time(hour: real): void { root.forcedHour = hour; }
        function weather(name: string): void { RainState.forcedCondition = name; }
        function season(name: string): void { root.forcedSeason = name; }
        function cpu(level: real): void { root.forcedCpu = level; }
        function ram(percent: real): void { root.forcedRam = percent; }
        function wind(strength: real): void { root.forcedWind = strength; }
        function auto(): void {
            root.forcedWind = -1;
            root.forcedHour = -1;
            root.forcedSeason = "";
            root.forcedCpu = -1;
            root.forcedRam = -1;
            RainState.forcedCondition = "";
        }
        function status(): string {
            return "covered=" + root.covered + " season=" + root.season + " weather=" + RainState.condition
                + " wind=" + root.windiness.toFixed(2) + " empty=" + root.empty
                + " chop=" + root.chop.toFixed(2) + " t=" + root.t.toFixed(1);
        }
    }
}
