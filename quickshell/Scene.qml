import QtQuick
import QtQuick.Shapes
import "SceneData.js" as Data

// The animated landscape, designed for 1920x1080. Solid fills only: no gradients, no opacity.
Item {
    id: scene

    readonly property int horizon: 720
    readonly property real t: SceneState.t
    readonly property real phase: SceneState.wavePhase
    readonly property real chop: SceneState.chop
    readonly property string weather: RainState.condition
    // what actually falls: nothing when the effects are switched off
    readonly property string precipitation: RainState.forced ? "rain" : !RainState.enabled ? ""
        : weather === "rain" || weather === "thunder" ? "rain" : weather === "snow" ? "snow" : ""
    readonly property color flashColor: mix(tone("halo", 1), "#fdf3e1", 0.65)
    readonly property string season: SceneState.season

    // ================= colours =================
    function mix(a, b, f) { return SceneState.mix(a, b, f); }
    readonly property var blend: SceneState.blend

    readonly property real gloom: weather === "thunder" ? 0.7 : weather === "rain" ? 0.55
        : weather === "snow" ? 0.4 : weather === "cloudy" ? 0.35 : 0
    readonly property color grey: blend.a === "day" || blend.b === "day" ? "#7d8797" : "#333a4d"
    readonly property color seasonTint: season === "winter" ? "#8fa8c8" : season === "spring" ? "#2f6b4a"
        : season === "summer" ? "#1f5a30" : "#8a3b12"

    function tone(key, index) { return SceneState.tone(key, index); }
    function sky(i) { return flash ? mix(tone("sky", i), flashColor, 0.6) : mix(tone("sky", i), grey, gloom); }
    function ridge(i) {
        const base = mix(tone("ridges", i), tone("shore"), [0.22, 0.12, 0.05][i]);
        return mix(mix(base, grey, gloom * 0.2), seasonTint, season === "winter" ? 0.12 : 0.06);
    }
    function water(i) { return mix(tone("water", i), grey, gloom * 0.6); }
    readonly property color shoreColor: mix(tone("shore"), seasonTint, 0.2)
    readonly property color snowColor: mix("#eef3ff", tone("sky", 3), 0.25)
    readonly property bool dark: blend.a === "night" || blend.b === "night"

    // ================= sun and moon =================
    // Both follow sunrise and sunset of the chosen city. For 45 minutes after sunset the
    // sun sinks behind the mountains while the moon climbs out of them; the reverse
    // happens in the 45 minutes before sunrise.
    readonly property real twilight: 2700    // seconds
    readonly property real depthBelow: 320   // far enough to be completely hidden
    readonly property real moonDepth: 500
    function ease(f) {
        const x = Math.max(0, Math.min(1, f));
        return x * x * (3 - 2 * x);
    }
    function pathX(a) { return 220 + 1480 * a; }
    function pathY(a) { return 640 - 380 * Math.sin(Math.PI * a); }

    readonly property bool night: SceneState.clock < SceneState.rise || SceneState.clock > SceneState.set
    // 0 = on its path, 1 = fully below the mountains
    readonly property real sunSunk: {
        const c = SceneState.clock;
        if (!night)
            return 0;
        const away = c > SceneState.set ? c - SceneState.set : SceneState.rise - c;
        return ease(away / twilight);
    }
    readonly property real sunArc: Math.max(0, Math.min(1, (SceneState.clock - SceneState.rise) / (SceneState.set - SceneState.rise)))
    readonly property real sunX: pathX(sunArc)
    readonly property real sunY: pathY(sunArc) + depthBelow * sunSunk

    readonly property real nightStart: SceneState.clock > SceneState.set ? SceneState.set : SceneState.set - 86400
    readonly property real nightEnd: SceneState.clock > SceneState.set ? SceneState.rise + 86400 : SceneState.rise
    readonly property real moonSunk: night
        ? 1 - ease(Math.min(SceneState.clock - nightStart, nightEnd - SceneState.clock) / twilight) : 1
    readonly property real moonArc: night ? (SceneState.clock - nightStart) / (nightEnd - nightStart) : 0
    readonly property real moonX: pathX(moonArc)
    // the moon climbs well clear of the mountains, so its rising can be seen
    readonly property real moonY: 340 - 120 * Math.sin(Math.PI * moonArc) + moonDepth * moonSunk

    // whichever stands higher is mirrored in the lake
    readonly property bool moon: moonY < sunY
    readonly property real orbX: moon ? moonX : sunX
    readonly property real orbR: moon ? 74 : 166
    readonly property real orbShown: 1 - (moon ? moonSunk : sunSunk)

    // gusts: the slant of the rain slowly swells and eases
    readonly property real gale: SceneState.windiness
    readonly property real wind: 0.04 + gale * (0.36 + 0.07 * Math.sin(t * 0.9) + 0.04 * Math.sin(t * 2.3))

    // ================= lightning =================
    property bool flash: false
    property real boltX: 500
    Timer {
        interval: 3500
        running: scene.weather === "thunder" && RainState.enabled && !SceneState.covered
        repeat: true
        onTriggered: {
            interval = 2500 + Math.random() * 6000;
            scene.boltX = 150 + Math.random() * 1600;
            strike.restart();
            SceneState.struck();
        }
    }
    SequentialAnimation {    // real lightning flickers twice
        id: strike
        PropertyAction { target: scene; property: "flash"; value: true }
        PauseAnimation { duration: 90 }
        PropertyAction { target: scene; property: "flash"; value: false }
        PauseAnimation { duration: 80 }
        PropertyAction { target: scene; property: "flash"; value: true }
        PauseAnimation { duration: 140 }
        PropertyAction { target: scene; property: "flash"; value: false }
    }

    // ================= helpers =================
    // Deterministic 0..1 noise, so particles keep their places between reloads
    function rnd(i, k) {
        const v = Math.sin(i * 127.1 + k * 311.7) * 43758.5453;
        return v - Math.floor(v);
    }
    function toPath(poly) {
        const p = poly.map(q => Qt.point(q[0], q[1]));
        p.push(p[0]);
        return p;
    }
    function wavyBand(i) {
        const tops = [0, 120, 215, 300, 375, 445, 510, 575, 640];
        const p = [];
        for (let x = 0; x <= 1960; x += 40)
            p.push([x, tops[i] + 14 * Math.sin(x / 260 + (i - 1) * 1.7) + 6 * Math.sin(x / 97 + i - 1)]);
        p.push([1920, horizon], [0, horizon]);
        return toPath(p);
    }

    // ---- mountain details, worked out from the ridge outline ----
    function heightAt(line, x) {
        for (let i = 1; i < line.length; i++) {
            const a = line[i - 1], b = line[i];
            if (x <= b[0])
                return b[0] === a[0] ? b[1] : a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0]);
        }
        return line[line.length - 1][1];
    }
    // every stretch of outline that rises clearly above `level`, cut exactly at that level
    function summits(line, level) {
        const out = [];
        let run = [];
        for (let i = 0; i < line.length; i++) {
            const p = line[i], prev = line[i - 1];
            const above = p[1] < level;
            if (prev && above !== (prev[1] < level))
                run.push([prev[0] + (p[0] - prev[0]) * (level - prev[1]) / (p[1] - prev[1]), level]);
            if (above)
                run.push(p);
            if (run.length && (!above || i === line.length - 1)) {
                const top = run.reduce((a, b) => b[1] < a[1] ? b : a);
                if (level - top[1] > 30)
                    out.push({ pts: run, top: top });
                run = [];
            }
        }
        return out;
    }
    // Lower edge of a snow cap, right to left: a soft, uneven line. Its bumps are tied
    // to x, so they only move with the level, and they fade out towards both ends.
    function snowEdge(line, pts, level) {
        const a = pts[0][0], b = pts[pts.length - 1][0];
        const edge = [];
        for (let k = Math.floor(b / 5); k * 5 > a; k--) {
            const x = k * 5;
            const grow = Math.min(1, (x - a) / 40, (b - x) / 40);
            const offset = 5 * Math.sin(x / 17) + 3 * Math.sin(x / 7.5 + 2) + 2 * Math.sin(x / 41 + 1);
            edge.push([x, Math.max(level + offset * grow, heightAt(line, x))]);
        }
        return edge;
    }
    function snowCaps(line, level) {
        return summits(line, level).map(s => toPath(s.pts.concat(snowEdge(line, s.pts, level))));
    }
    // The side of each summit facing away from the light: from the peak down the
    // outline to the next valley, then back up inside the mountain. No flat edges.
    function shadedFaces(line, level) {
        return summits(line, level).map(s => {
            let i = line.findIndex(p => p[0] >= s.top[0] && p[1] === s.top[1]);
            const face = [line[i]];
            let low = line[i];
            while (++i < line.length && line[i][1] > low[1] - 10 && line[i][0] - s.top[0] < 130) {
                face.push(line[i]);
                if (line[i][1] > low[1])
                    low = line[i];
            }
            face.length = face.indexOf(low) + 1;
            const dx = low[0] - s.top[0], dy = low[1] - s.top[1];
            const spine = [[0.5, 0.86], [0.2, 0.6], [0.24, 0.42], [0.06, 0.2]].map(f => [s.top[0] + dx * f[0], s.top[1] + dy * f[1]]);
            return toPath(face.concat(spine));
        });
    }
    function snowShade(line, level) {
        return summits(line, level).map(s => {
            const right = s.pts.slice(s.pts.indexOf(s.top));
            const end = right[right.length - 1];
            const split = s.top[0] + (end[0] - s.top[0]) * 0.25;
            const full = [end].concat(snowEdge(line, s.pts, level), [s.pts[0]]);
            // follow the cap's edge up to exactly `split`, so no tooth pops in or out
            const edge = full.filter(p => p[0] > split);
            const p = edge[edge.length - 1], q = full[edge.length];
            const foot = p[1] + (q[1] - p[1]) * (p[0] - split) / (p[0] - q[0]);
            return toPath(right.concat(edge.slice(1), [[split, foot], [s.top[0] + (split - s.top[0]) * 0.3, (s.top[1] + foot) / 2]]));
        });
    }

    component Flat: Shape {
        id: flat
        property var polys: []
        property color fill: "black"
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillColor: flat.fill
            fillRule: ShapePath.WindingFill
            PathMultiline { paths: flat.polys }
        }
    }
    component Snow: Item {
        id: cap
        property real from: 0
        property real to: 0
        property real level: 500
        property color fill: "white"
        property color rock: "grey"
        readonly property var part: Data.ridges[0].filter(p => p[0] >= from && p[0] <= to)

        Flat {
            polys: scene.snowCaps(cap.part, cap.level)
            fill: cap.fill
        }
        Flat {
            polys: scene.snowShade(cap.part, cap.level)
            fill: scene.mix(cap.fill, cap.rock, 0.3)
        }
    }
    // Rain or snow far away: one fixed pattern per layer that slides and repeats, which
    // costs almost nothing. It stops at the far shore; nearer mountains cover it.
    component Distant: Item {
        id: far
        property int tier: 0
        property color rock: "grey"
        readonly property bool snowing: scene.precipitation === "snow"
        readonly property int period: 360
        readonly property real fallen: snowing ? (scene.t * (14 + 7 * far.tier)) % period
                                               : (scene.rainClock * (260 + 100 * far.tier)) % period
        readonly property var strokes: {
            const out = [], count = Math.round((far.snowing ? 90 : 130) * Math.max(0.15, RainState.intensity));
            const length = far.snowing ? 0.1 : 6 + 3 * far.tier;
            for (let i = 0; i < count; i++) {
                const x = scene.rnd(i, 50 + far.tier) * 2300 - 200, y = scene.rnd(i, 60 + far.tier) * far.period;
                out.push([Qt.point(x, y), Qt.point(x + length * 0.15, y + length)]);
            }
            return out;
        }
        visible: scene.precipitation !== ""
        width: 1920
        height: scene.horizon
        clip: true
        Repeater {
            model: far.visible ? 3 : 0
            Shape {
                required property int index
                y: (index - 1) * far.period + far.fallen
                x: far.snowing ? 12 * Math.sin(scene.t * 0.5 + far.tier) : ((index - 1) * far.period + far.fallen) * 0.15
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: scene.flash ? "#fdf3e1" : scene.mix(far.rock, "#fdf3e1", 0.24 + 0.08 * far.tier)
                    strokeWidth: far.snowing ? 2 + far.tier * 0.7 : 1 + 0.25 * far.tier
                    capStyle: ShapePath.RoundCap
                    fillColor: "transparent"
                    PathMultiline { paths: far.strokes }
                }
            }
        }
    }
    component Dot: Rectangle {
        property real cx: 0
        property real cy: 0
        property real r: 1
        x: cx - r
        y: cy - r
        width: 2 * r
        height: 2 * r
        radius: r
        antialiasing: true
    }
    component Pill: Rectangle {
        radius: height / 2
        antialiasing: true
    }

    // ================= sky =================
    Rectangle { width: 1920; height: scene.horizon; color: scene.sky(0) }
    Repeater {
        model: 8
        Flat {
            required property int index
            polys: [scene.wavyBand(index + 1)]
            fill: scene.sky(index + 1)
        }
    }

    // stars
    Repeater {
        model: Data.stars
        Dot {
            required property var modelData
            required property int index
            cx: modelData[0]
            cy: modelData[1]
            // twinkle by changing size, never by fading
            r: modelData[2] * (Math.sin(scene.t * 2 + index) > 0.93 ? 1.8 : 1)
            color: index % 3 === 0 ? "#fdf3e1" : index % 3 === 1 ? "#cfc4ee" : "#a99bd6"
            visible: scene.gloom === 0 && (scene.dark || (scene.blend.a !== "day" && scene.blend.b !== "day" && index % 3 === 0))
        }
    }

    // sun and moon, both drawn behind the mountains and the lake
    component Orb: Item {
        id: orb
        property real r: 100
        property color disc
        Dot { r: orb.r * 1.4; color: scene.mix(scene.tone("halo", 0), scene.grey, scene.gloom) }
        Dot { r: orb.r * 1.2; color: scene.mix(scene.tone("halo", 1), scene.grey, scene.gloom) }
        Dot { r: orb.r; color: orb.disc }
    }
    readonly property bool skyClear: weather !== "rain" && weather !== "thunder"
    Orb {
        x: scene.sunX
        y: scene.sunY
        r: 166
        disc: scene.mix(scene.tone("disc"), scene.grey, scene.gloom * 0.4)
        visible: scene.skyClear && scene.sunSunk < 1
    }
    Orb {
        x: scene.moonX
        y: scene.moonY
        r: 74
        disc: "#e8ecf7"
        visible: scene.skyClear && scene.moonSunk < 1
        Dot { cx: -24; cy: -18; r: 17; color: "#c9d0e4" }
        Dot { cx: 27; cy: 13; r: 11; color: "#c9d0e4" }
        Dot { cx: -7; cy: 33; r: 8; color: "#c9d0e4" }
    }

    // clouds: more of them the cloudier it really is
    Repeater {
        model: 14
        Item {
            id: cloud
            required property int index
            readonly property int wanted: scene.weather === "clear" ? Math.round(RainState.cloudCover / 20)
                : scene.weather === "cloudy" ? Math.max(6, Math.round(RainState.cloudCover / 9)) : 14
            readonly property color fill: scene.flash ? scene.mix(scene.flashColor, scene.tone("sky", 5), 0.35)
                : scene.mix(scene.mix(scene.tone("sky", 5), scene.dark ? "#59627f" : "#f4f6fb", 0.45),
                            scene.grey, scene.gloom * (index % 2 ? 0.9 : 0.6))
            visible: index < wanted
            scale: 0.6 + scene.rnd(index, 1) * 0.8
            x: (scene.rnd(index, 2) * 2400 + SceneState.windPhase * (3 + 6 * scene.rnd(index, 3))) % 2400 - 340
            y: 50 + scene.rnd(index, 4) * 300
            Dot { cx: 60; cy: 42; r: 34; color: cloud.fill }
            Dot { cx: 112; cy: 26; r: 50; color: cloud.fill }
            Dot { cx: 168; cy: 40; r: 38; color: cloud.fill }
            Pill { x: 14; y: 38; width: 200; height: 40; color: cloud.fill }
        }
    }

    // birds
    Repeater {
        model: [[800, 380, 17], [852, 355, 12], [885, 397, 10], [760, 338, 8]]
        Shape {
            id: bird
            required property var modelData
            required property int index
            readonly property real s: modelData[2]
            readonly property real flap: s * (0.35 + 0.35 * Math.sin(scene.t * 6 + index * 2))
            x: modelData[0] + 30 * Math.sin(scene.t * 0.2 + index)
            y: modelData[1] + 8 * Math.sin(scene.t * 0.5 + index * 3)
            visible: !scene.dark && scene.gloom < 0.5
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "#2b1d45"
                strokeWidth: bird.s * 0.18
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                startX: -bird.s
                startY: 0
                PathQuad { x: 0; y: 0; controlX: -bird.s / 2; controlY: -bird.flap }
                PathQuad { x: bird.s; y: 0; controlX: bird.s / 2; controlY: -bird.flap }
            }
        }
    }

    // gusts you can see: a few thin tapered wisps, close to the sky's own colour
    Repeater {
        model: 6
        Shape {
            id: gust
            required property int index
            readonly property real run: (scene.rnd(index, 80) * 2800 + SceneState.windPhase * (110 + 60 * scene.rnd(index, 81))) % 2800
            visible: index < Math.round((scene.gale - 0.35) * 9)
            x: run - 500
            y: 110 + index * 85 + 40 * scene.rnd(index, 82)
            scale: 0.6 + 0.5 * scene.rnd(index, 83)
            preferredRendererType: Shape.CurveRenderer
            ShapePath {    // pointed at both ends, thickest near the front
                strokeWidth: -1
                fillColor: scene.mix(scene.sky(4), "#fdf3e1", 0.22)
                PathSvg { path: "M0,0 C90,-9 170,5 300,-4 C175,10 90,-4 0,0 Z" }
            }
            ShapePath {
                strokeWidth: -1
                fillColor: scene.mix(scene.sky(4), "#fdf3e1", 0.16)
                PathSvg { path: "M110,16 C160,11 205,19 270,13 C205,22 160,15 110,16 Z" }
            }
        }
    }

    // lightning bolt: a cream core inside a rim of the sunset colour
    Shape {
        visible: scene.flash
        x: scene.boltX
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: scene.tone("halo", 1)
            strokeWidth: 12
            joinStyle: ShapePath.RoundJoin
            fillColor: scene.tone("halo", 1)
            PathMultiline { paths: [scene.toPath([[40, 120], [95, 120], [55, 320], [100, 320], [0, 600], [30, 380], [-12, 380]])] }
        }
        ShapePath {
            strokeWidth: -1
            fillColor: "#fdf3e1"
            PathMultiline { paths: [scene.toPath([[40, 120], [95, 120], [55, 320], [100, 320], [0, 600], [30, 380], [-12, 380]])] }
        }
    }

    // ================= mountains =================
    // far to near, each with its own shading and snow so nearer ones cover them properly
    Repeater {
        model: 3
        Item {
            id: range
            required property int index
            readonly property var line: Data.ridges[index]
            readonly property color rock: scene.ridge(index)
            readonly property color snow: scene.mix(scene.snowColor, rock, 0.12)

            Flat {
                polys: [scene.toPath(range.line.concat([[1920, scene.horizon], [0, scene.horizon]]))]
                fill: range.rock
            }
            Flat {
                polys: scene.shadedFaces(range.line, [630, 655, 690][range.index])
                fill: scene.mix(range.rock, scene.tone("shore"), 0.2)
            }
            // left mountain: its snow line is the RAM gauge, all year round
            Snow {
                visible: range.index === 0
                from: 0
                to: 520
                level: 498 + SceneState.ram
                fill: range.snow
                rock: range.rock
            }
            // winter: two other peaks get snow
            Snow {
                visible: range.index === 0 && scene.season === "winter"
                from: 600
                to: 830
                level: 590
                fill: range.snow
                rock: range.rock
            }
            Snow {
                visible: range.index === 0 && scene.season === "winter"
                from: 1420
                to: 1830
                level: 535
                fill: range.snow
                rock: range.rock
            }
            // low mist drifting in the valley behind the next range
            Repeater {
                model: range.index < 2 ? 4 : 0
                Item {
                    id: mist
                    required property int index
                    readonly property real long: 160 + 220 * scene.rnd(index, 70 + range.index)
                    readonly property color fill: scene.mix(range.rock, scene.sky(6), 0.22)
                    visible: scene.precipitation === "rain"
                    x: (index * 650 + range.index * 330 + 300 * scene.rnd(index, 72 + range.index) + SceneState.windPhase * (3 + 2 * range.index)) % 2600 - 560
                    y: 645 + 30 * range.index + 30 * scene.rnd(index, 74)
                    Pill { width: mist.long; height: 6; color: mist.fill }
                    Pill { x: mist.long * 0.35; y: -11; width: mist.long * 0.45; height: 5; color: mist.fill }
                }
            }
            Distant { tier: range.index; rock: range.rock }
        }
    }
    // (the loop above draws bare rock; snow belongs to particular peaks)
    // RAM above 90%: puffs of snow tumble down the left mountain
    Repeater {
        model: 14
        Dot {
            required property int index
            readonly property real run: (scene.t / 2.5 + scene.rnd(index, 40) * 0.25) % 1.6
            visible: SceneState.ram > 90 && run < 1
            cx: 280 - 150 * run + 40 * (scene.rnd(index, 41) - 0.5)
            cy: 485 + 115 * run * run + 18 * scene.rnd(index, 42)
            r: (3 + 11 * run) * (0.5 + scene.rnd(index, 43))
            color: scene.snowColor
        }
    }

    // ================= lake: choppier when the CPU works harder =================
    Rectangle { y: scene.horizon; width: 1920; height: 1080 - scene.horizon; color: scene.water(2) }
    Rectangle { y: scene.horizon; width: 1920; height: 46; color: scene.water(0) }
    Rectangle { y: scene.horizon + 46; width: 1920; height: 60; color: scene.water(1) }

    // reflection of the sun or moon
    Repeater {
        model: 66    // 22 rows of 3 strokes
        Pill {
            required property int index
            readonly property int row: Math.floor(index / 3)
            readonly property int col: index % 3
            readonly property real depth: row / 22
            readonly property real span: scene.orbR * 1.9 * scene.orbShown * (1 - 0.78 * depth) * (0.75 + 0.35 * scene.rnd(row, 5))
            visible: scene.skyClear && scene.orbShown > 0.1
            width: Math.max(8, span / 3 * (0.5 + 0.6 * scene.rnd(index, 6)))
            height: 4 + 5 * depth
            x: scene.orbX - span / 2 + col * span / 3
               + Math.sin(scene.phase * 1.6 + row * 0.9 + col * 2) * (3 + scene.chop * 45)
            y: scene.horizon + 8 + row * (12 + 4 * depth)
               + Math.sin(scene.phase * 2.3 + index) * scene.chop * 7
            color: scene.mix(scene.moon ? "#c9d0e4" : scene.tone("disc"), scene.water(2), depth * 0.55)
        }
    }

    // ripples
    Repeater {
        model: 70
        Pill {
            required property int index
            readonly property real baseY: scene.horizon + 14 + scene.rnd(index, 7) * 320
            width: (25 + scene.rnd(index, 8) * 105) * (1 - 0.4 * scene.chop)
            height: 3 + 2 * scene.chop
            x: scene.rnd(index, 9) * 1960 - 40 + Math.sin(scene.phase + index) * (6 + scene.chop * 40)
            y: baseY + Math.sin(scene.phase * 1.7 + index * 2) * (1 + scene.chop * 12)
            color: scene.mix(scene.water(0), scene.tone("sky", 5), 0.25)
        }
    }

    // wave crests: appear and grow with load, white caps when it is very busy
    Repeater {
        model: 90
        Flat {
            required property int index
            readonly property real depth: scene.rnd(index, 10)
            readonly property real swell: Math.max(0, Math.sin(scene.phase * 1.4 + index * 1.3))
            readonly property real w: 30 + 60 * depth
            readonly property real h: (4 + 26 * scene.chop) * (0.4 + depth) * swell
            visible: index < Math.round(Math.max(0, scene.chop - 0.12) * 105) && h > 2
            x: (scene.rnd(index, 11) * 2000 + scene.phase * (10 + 25 * depth)) % 2000 - 60
            y: scene.horizon + 30 + depth * 300
            fill: scene.chop > 0.6 && index % 3 === 0 ? scene.snowColor
                : scene.mix(scene.water(0), scene.tone("sky", 6), 0.45)
            polys: [[Qt.point(0, 0), Qt.point(w * 0.62, -h), Qt.point(w * 0.7, -h * 0.55), Qt.point(w, 0), Qt.point(0, 0)]]
        }
    }

    // ================= foreground =================
    Repeater {
        model: Data.ground    // shores and trunks
        Flat {
            required property var modelData
            polys: [scene.toPath(modelData)]
            fill: scene.shoreColor
        }
    }
    // the pines bend with the wind, each a little out of step with the others
    Repeater {
        model: Data.pines
        Item {
            id: pine
            required property var modelData
            required property int index
            readonly property var tip: modelData[0]
            readonly property real foot: Math.max(...modelData.map(q => q[1]))
            readonly property real high: foot - tip[1]
            transform: Rotation {
                origin.x: pine.tip[0]
                origin.y: pine.foot
                angle: scene.gale * (1.2 + 1.3 * Math.sin(scene.t * 1.9 + pine.index * 1.7)
                                     + 0.5 * Math.sin(scene.t * 3.7 + pine.index))
                       + 0.15 * Math.sin(scene.t * 0.8 + pine.index)
            }
            Flat {
                polys: [scene.toPath(pine.modelData)]
                fill: scene.shoreColor
            }
            Flat {    // winter: snow on the tip
                visible: scene.season === "winter"
                fill: scene.snowColor
                polys: {
                    const x = pine.tip[0], y = pine.tip[1], h = pine.high;
                    return [scene.toPath([pine.tip, [x - h * 0.09, y + h * 0.19], [x - h * 0.03, y + h * 0.15],
                                          [x, y + h * 0.21], [x + h * 0.04, y + h * 0.15], [x + h * 0.09, y + h * 0.19]])];
                }
            }
        }
    }
    // winter: snow along the shores
    Flat {
        visible: scene.season === "winter"
        fill: scene.snowColor
        polys: Data.ground.slice(0, 2).map(p => {
            const edge = p.slice(1, -1);
            return scene.toPath(edge.concat(edge.slice().reverse().map(q => [q[0], q[1] + 14])));
        })
    }
    // spring flowers along the shores
    Repeater {
        model: 50
        Dot {
            required property int index
            readonly property bool onLeft: index % 2 === 0
            visible: scene.season === "spring"
            cx: onLeft ? scene.rnd(index, 12) * 520 : 1400 + scene.rnd(index, 12) * 520
            cy: (onLeft ? 850 + cx * 0.36 : 840 + (1920 - cx) * 0.4) + scene.rnd(index, 13) * 70
            r: 3 + 2 * scene.rnd(index, 14)
            color: ["#f4a6c0", "#fdf3e1", "#ffd36e"][index % 3]
        }
    }

    // ================= drifting things =================
    // autumn leaves: pointed outline with a stem and a midrib
    Repeater {
        model: 14
        Item {
            id: leaf
            required property int index
            readonly property real speed: 22 + 26 * scene.rnd(index, 15)
            readonly property color fill: scene.mix(["#e8772e", "#c4432b", "#e0af3a"][index % 3], scene.sky(2), scene.gloom * 0.7)
            visible: scene.season === "autumn"
            x: (scene.rnd(index, 16) * 2000 + SceneState.windPhase * speed * 0.3 + 40 * Math.sin(scene.t + index)) % 2000 - 40
            y: (scene.rnd(index, 17) * 1100 + scene.t * speed) % 1100 - 20
            scale: 0.8 + 0.5 * scene.rnd(index, 23)
            // swings and slowly turns while falling
            rotation: index * 70 + scene.t * speed * 0.8 + 35 * Math.sin(scene.t * 2 + index)
            Shape {
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: -1
                    fillColor: leaf.fill
                    PathSvg { path: "M-13,0 Q-6,-11 4,-8 Q10,-5 15,0 Q10,5 4,8 Q-6,11 -13,0 Z" }
                }
                ShapePath {   // stem and midrib
                    strokeColor: "#6b2f1a"
                    strokeWidth: 1.6
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathSvg { path: "M-20,3 Q-16,0 -13,0 L9,0" }
                }
            }
        }
    }
    // spring blossom
    Repeater {
        model: 24
        Rectangle {
            required property int index
            readonly property real speed: 25 + 35 * scene.rnd(index, 15)
            visible: scene.season === "spring"
            width: 8
            height: 6
            radius: 3
            antialiasing: true
            color: ["#f4a6c0", "#fbd3df"][index % 2]
            x: (scene.rnd(index, 16) * 2000 + SceneState.windPhase * speed * 0.3 + 40 * Math.sin(scene.t + index)) % 2000 - 40
            y: (scene.rnd(index, 17) * 1100 + scene.t * speed) % 1100 - 20
            rotation: (scene.t * speed * 3 + index * 40) % 360
        }
    }
    // summer fireflies after sunset
    Repeater {
        model: 30
        Dot {
            required property int index
            visible: scene.season === "summer" && scene.dark && scene.gloom < 0.5 && Math.sin(scene.t * 2.1 + index * 5) > -0.2
            cx: (index % 2 ? 40 : 1400) + scene.rnd(index, 18) * 480 + 30 * Math.sin(scene.t * 0.7 + index)
            cy: 760 + scene.rnd(index, 19) * 270 + 20 * Math.sin(scene.t * 1.1 + index * 2)
            r: 3.5
            color: "#e9ff7a"
        }
    }
    // ================= rain and snow =================
    // Behind all windows, in colours taken from the sky. The bar's slider sets how much.
    // rain has its own clock at screen rate: it is too fast for the 30 fps one
    property real rainClock: 0
    FrameAnimation {
        running: scene.precipitation === "rain" && !SceneState.covered
        onTriggered: scene.rainClock += Math.min(frameTime, 0.1)
    }
    Repeater {
        model: 360
        Item {
            id: drop
            required property int index
            readonly property real depth: scene.rnd(index, 30)    // 0 far .. 1 near
            readonly property real speed: 650 + 550 * depth
            readonly property real landY: scene.horizon + 15 + depth * 300 + 30 * scene.rnd(index, 31)
            readonly property real fall: (landY + 40) / speed     // seconds in the air
            readonly property real splash: 0.22
            readonly property real p: (scene.rainClock + scene.rnd(index, 32) * 7) % (fall + splash)
            readonly property bool falling: p < fall
            readonly property real s: (p - fall) / splash
            readonly property real y0: -40 + speed * p
            readonly property real x0: scene.rnd(index, 33) * 2420 - 500
            readonly property color tint: scene.flash ? "#fdf3e1"
                : scene.mix(scene.tone("sky", 7), "#fdf3e1", 0.18 + 0.42 * depth)
            visible: scene.precipitation === "rain"
                && index < (scene.weather === "thunder" ? 360 : 260) * Math.max(0.15, RainState.intensity)

            Pill {    // the falling streak, slanted by the wind
                visible: drop.falling
                width: 1.5 + 1.5 * drop.depth
                height: 12 + 22 * drop.depth
                x: drop.x0 + drop.y0 * scene.wind
                y: drop.y0 - height
                rotation: -Math.atan(scene.wind) * 180 / Math.PI
                color: drop.tint
            }
            Repeater {    // two small dashes spreading where it lands
                model: 2
                Pill {
                    required property int index
                    visible: !drop.falling
                    width: (3 + 8 * drop.depth) * (1 - 0.5 * drop.s)
                    height: 2 + drop.depth
                    x: drop.x0 + drop.landY * scene.wind + (index ? 1 : -1) * (2 + 14 * drop.s * (0.4 + drop.depth)) - width / 2
                    y: drop.landY - 5 * Math.sin(Math.PI * Math.max(0, drop.s))
                    color: drop.tint
                }
            }
        }
    }
    Repeater {
        model: 300
        Dot {
            required property int index
            readonly property real depth: scene.rnd(index, 20)
            visible: scene.precipitation === "snow" && index < 300 * Math.max(0.2, RainState.intensity)
            r: 1.5 + 3 * depth
            color: scene.mix(scene.tone("sky", 6), scene.snowColor, 0.45 + 0.55 * depth)
            cx: (scene.rnd(index, 21) * 1920 + 30 * Math.sin(scene.t * 0.8 + index) + SceneState.windPhase * 12) % 1920
            cy: (scene.rnd(index, 22) * 1100 + scene.t * (35 + 70 * depth)) % 1100 - 10
        }
    }
}
