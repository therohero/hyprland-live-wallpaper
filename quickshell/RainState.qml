pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Shared state + Open-Meteo polling. Purely visual: nothing here touches your system.
Singleton {
    id: root

    // ---- settings ----
    property string city: "New York"     // any city name Open-Meteo can geocode
    property bool enabled: true        // master toggle (bar)
    property real intensity: 0.6       // 0..1 (bar slider)
    property bool collideWindows: false // true = drops land on window tops (polls hyprctl); false = ignore windows
    property bool forced: false        // debug: `qs ipc call rain force true`

    // ---- state ----
    property string apiCondition: "clear"  // clear | cloudy | rain | snow | thunder
    property string forcedCondition: ""     // debug override, "" = live weather
    readonly property string condition: forcedCondition !== "" ? forcedCondition : apiCondition
    readonly property bool apiRaining: condition === "rain" || condition === "thunder"
    property real cloudCover: 0        // 0..100
    property real windSpeed: 0         // km/h
    property bool sound: true          // desktop weather sounds
    property real sunrise: 0           // epoch seconds, today at the chosen city (0 = unknown)
    property real sunset: 0
    property real lastFetch: 0
    property real lat: NaN
    property real lon: NaN
    property string status: "waiting"
    property bool loaded: false        // saved city restored (or none saved)
    readonly property string stateFile: Quickshell.env("HOME") + "/.local/state/quickshell/city.json"
    readonly property bool raining: enabled && (forced || apiRaining)

    // Pick a city from the picker: coordinates are already known, so skip geocoding.
    function setLocation(name, latitude, longitude) {
        city = name;
        lat = latitude;
        lon = longitude;
        apiCondition = "clear";
        cloudCover = 0;
        windSpeed = 0;
        sunrise = 0;
        sunset = 0;
        lastFetch = 0;
        status = "located " + name;
        save.command = ["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf %s "$2" > "$1"', "sh", stateFile,
            JSON.stringify({ name: name, lat: latitude, lon: longitude })];
        save.running = false;
        save.running = true;
        refresh();
    }

    function refresh() {
        if (isNaN(lat)) {
            if (!geo.running) geo.running = true;
        } else if (!weather.running) {
            weather.running = true;
        }
    }

    Timer {
        interval: 30 * 1000   // also retries quickly if the network is not up yet at boot
        running: root.loaded
        repeat: true
        triggeredOnStart: true
        // fetch every 10 minutes; until one succeeds, retry every 30 s
        onTriggered: if (Date.now() - root.lastFetch > 10 * 60 * 1000) root.refresh()
    }

    // Restore the last picked city
    Process {
        running: true
        command: ["sh", "-c", 'cat "$1" 2>/dev/null; true', "sh", root.stateFile]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const s = JSON.parse(text);
                    root.city = s.name;
                    root.lat = s.lat;
                    root.lon = s.lon;
                } catch (e) {}
                root.loaded = true;
            }
        }
    }

    Process { id: save }

    // 1) city name -> coordinates
    Process {
        id: geo
        command: ["curl", "-sf", "--max-time", "10",
            "https://geocoding-api.open-meteo.com/v1/search?count=1&name=" + encodeURIComponent(root.city)]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text).results[0];
                    root.lat = r.latitude;
                    root.lon = r.longitude;
                    root.status = "located " + r.name;
                    root.refresh();
                } catch (e) {
                    root.status = "city not found / offline";
                }
            }
        }
    }

    // 2) coordinates -> current weather
    Process {
        id: weather
        command: ["curl", "-sf", "--max-time", "10",
            "https://api.open-meteo.com/v1/forecast?latitude=" + root.lat + "&longitude=" + root.lon
            + "&current=weather_code,cloud_cover,wind_speed_10m&daily=sunrise,sunset&timezone=auto&timeformat=unixtime&forecast_days=1"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    const code = r.current.weather_code;
                    // WMO codes: 2-48 cloud/fog, 51-67 and 80-82 rain, 71-77 and 85-86 snow, 95+ thunderstorm
                    root.apiCondition = code >= 95 ? "thunder"
                        : (code >= 71 && code <= 77) || code === 85 || code === 86 ? "snow"
                        : (code >= 51 && code <= 67) || (code >= 80 && code <= 82) ? "rain"
                        : code >= 2 ? "cloudy" : "clear";
                    root.cloudCover = r.current.cloud_cover;
                    root.windSpeed = r.current.wind_speed_10m;
                    root.sunrise = r.daily.sunrise[0];
                    root.sunset = r.daily.sunset[0];
                    root.lastFetch = Date.now();
                    root.status = root.apiCondition;
                } catch (e) {
                    root.status = "offline (keeping last state)";
                }
            }
        }
    }

    // Control from a terminal / keybind, e.g. `qs ipc call rain force true`
    IpcHandler {
        target: "rain"
        function toggle(): void { root.enabled = !root.enabled; }
        function force(on: bool): void { root.forced = on; }
        function intensity(v: real): void { root.intensity = Math.max(0, Math.min(1, v)); }
        function collide(on: bool): void { root.collideWindows = on; }
        function refresh(): void { root.refresh(); }
        function city(name: string): void { root.city = name; root.lat = NaN; root.lastFetch = 0; root.refresh(); }
    }
}
