import Quickshell
import Quickshell.Io
import QtQuick

ShellRoot {
    id: root

    property bool powerOpen: false
    property bool cityOpen: false
    property bool weatherOpen: false
    property real weatherX: 0

    // Animated wallpaper plus desktop icons (replaces hyprpaper)
    Desktop {}

    Bar {
        menuOpen: root.weatherOpen || root.cityOpen
        onPowerClicked: root.powerOpen = !root.powerOpen
        onCityClicked: root.cityOpen = !root.cityOpen
        onWeatherClicked: x => {
            root.weatherX = x
            root.weatherOpen = !root.weatherOpen
        }
    }

    PowerMenu {
        visible: root.powerOpen
        onCloseRequested: root.powerOpen = false
    }

    WeatherMenu {
        visible: root.weatherOpen
        centerX: root.weatherX
        onCloseRequested: root.weatherOpen = false
        onCityRequested: {
            root.weatherOpen = false
            root.cityOpen = true
        }
    }

    CityPicker {
        visible: root.cityOpen
        onCloseRequested: root.cityOpen = false
    }

    Launcher {
        id: launcher
    }

    Notifications {}

    // qs ipc call launcher toggle
    IpcHandler {
        target: "launcher"
        function toggle(): void {
            launcher.toggle()
        }
    }

    // qs ipc call city toggle
    IpcHandler {
        target: "city"
        function toggle(): void {
            root.cityOpen = !root.cityOpen
        }
    }

    // qs ipc call power toggle
    IpcHandler {
        target: "power"
        function toggle(): void {
            root.powerOpen = !root.powerOpen
        }
    }
}
