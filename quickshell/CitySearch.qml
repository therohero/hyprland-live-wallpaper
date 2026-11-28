import Quickshell.Io
import QtQuick

// Open-Meteo city search: set `query`, then `running = true`.
Process {
    id: proc

    property string query: ""
    signal found(var list)
    signal failed()

    command: ["curl", "-sf", "--max-time", "10",
        "https://geocoding-api.open-meteo.com/v1/search?count=8&name=" + encodeURIComponent(query)]

    stdout: StdioCollector {
        onStreamFinished: {
            try {
                proc.found(JSON.parse(text).results || [])
            } catch (e) {
                proc.failed()
            }
        }
    }
}
