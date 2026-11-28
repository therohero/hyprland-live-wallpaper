pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Samples CPU, RAM and Bluetooth once a second and keeps session statistics.
// Shared by the bar and the power menu.
Item {
    id: stats

    // ---- CPU ----
    property real cpu: 0
    property real cpuPeak: 0
    property real cpuAvg: 0
    property int cpuSamples: 0
    property int cpuAlerts: 0
    property bool alerting: false
    readonly property real alertThreshold: 80
    readonly property real rearmThreshold: 70

    // ---- RAM ----
    property real ramUsedGb: 0
    property real ramTotalGb: 0
    property real ramPercent: 0
    property real ramPeakPercent: 0

    // ---- Session ----
    readonly property real sessionStart: Date.now()
    property int sessionSeconds: 0

    // ---- Bluetooth ----
    property bool btPowered: false
    property string btDevice: ""

    // Fires once each time CPU crosses the alert threshold
    signal cpuAlert(real value)

    property var prevTotal: null
    property var prevIdle: null

    function memKb(lines, key) {
        const line = lines.find(l => l.startsWith(key + ":"))
        return line ? parseInt(line.split(/\s+/)[1]) : 0
    }

    function parseSystem(text) {
        const lines = text.split("\n")

        const cpuLine = lines.find(l => l.startsWith("cpu "))
        if (cpuLine) {
            const f = cpuLine.trim().split(/\s+/).slice(1).map(Number)
            const sum = f.reduce((a, b) => a + b, 0)
            const idle = (f[3] || 0) + (f[4] || 0)
            if (prevTotal !== null && sum > prevTotal) {
                const usage = 100 * (1 - (idle - prevIdle) / (sum - prevTotal))
                cpu = Math.max(0, Math.min(100, usage))
                cpuPeak = Math.max(cpuPeak, cpu)
                cpuSamples += 1
                cpuAvg += (cpu - cpuAvg) / cpuSamples
                checkAlert()
            }
            prevTotal = sum
            prevIdle = idle
        }

        const memTotal = memKb(lines, "MemTotal")
        const memAvail = memKb(lines, "MemAvailable")
        if (memTotal > 0) {
            ramTotalGb = memTotal / 1048576
            ramUsedGb = (memTotal - memAvail) / 1048576
            ramPercent = 100 * (memTotal - memAvail) / memTotal
            ramPeakPercent = Math.max(ramPeakPercent, ramPercent)
        }
    }

    function checkAlert() {
        if (!alerting && cpu > alertThreshold) {
            alerting = true
            cpuAlerts += 1
            cpuAlert(cpu)
        } else if (alerting && cpu < rearmThreshold) {
            alerting = false
        }
    }

    function parseBluetooth(text) {
        const lines = text.trim().split("\n")
        btPowered = lines[0] === "on"
        const dev = lines[1] || ""
        btDevice = dev.startsWith("Device") ? dev.split(" ").slice(2).join(" ") : ""
    }

    function formatDuration(s) {
        const pad = n => (n < 10 ? "0" : "") + n
        const h = Math.floor(s / 3600)
        const m = Math.floor((s % 3600) / 60)
        const sec = s % 60
        return h > 0 ? h + ":" + pad(m) + ":" + pad(sec) : pad(m) + ":" + pad(sec)
    }

    Process {
        id: systemSampler
        command: ["sh", "-c", "head -n1 /proc/stat; grep -E '^(MemTotal|MemAvailable):' /proc/meminfo"]
        stdout: StdioCollector {
            onStreamFinished: stats.parseSystem(this.text)
        }
    }

    Process {
        id: btSampler
        command: ["sh", "-c", "bluetoothctl show | grep -q 'Powered: yes' && echo on || echo off; bluetoothctl devices Connected | head -n1"]
        stdout: StdioCollector {
            onStreamFinished: stats.parseBluetooth(this.text)
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            systemSampler.running = true
            stats.sessionSeconds = Math.floor((Date.now() - stats.sessionStart) / 1000)
        }
    }

    Timer {
        interval: 15000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: btSampler.running = true
    }
}
