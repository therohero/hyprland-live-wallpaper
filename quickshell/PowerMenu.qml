import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

PanelWindow {
    id: menu

    signal closeRequested()

    // Set from visibility so the entrance animation plays each time it opens
    property bool shown: false
    onVisibleChanged: shown = visible

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusiveZone: 0
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    readonly property var actions: [
        { label: "Lock",     icon: "\uf023", cmd: ["loginctl", "lock-session"],    color: Theme.accent },
        { label: "Logout",   icon: "\uf08b", cmd: ["hyprctl", "dispatch", "exit"], color: Theme.yellow },
        { label: "Reboot",   icon: "\uf01e", cmd: ["systemctl", "reboot"],         color: Theme.accent2 },
        { label: "Shutdown", icon: "\uf011", cmd: ["systemctl", "poweroff"],       color: Theme.red }
    ]

    Process {
        id: runner
    }

    // Animate out first, then tell the shell to hide the window
    function close() {
        shown = false
        closeTimer.restart()
    }

    function run(cmd) {
        runner.running = false
        runner.command = cmd
        runner.running = true
        close()
    }

    Timer {
        id: closeTimer
        interval: Theme.animMed
        onTriggered: menu.closeRequested()
    }

    // Small tile for one statistic
    component StatTile: Rectangle {
        property string label: ""
        property string value: ""

        width: 124
        height: 60
        radius: 12
        color: Theme.surface
        border.color: Theme.border
        border.width: 1

        Column {
            anchors.centerIn: parent
            spacing: 4

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: label
                color: Theme.muted
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: value
                color: Theme.text
                font.family: Theme.fontFamily
                font.pixelSize: 16
                font.bold: true
            }
        }
    }

    // Dimmed backdrop
    Rectangle {
        anchors.fill: parent
        color: "#c00a0c12"
        opacity: menu.shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic }
        }
    }

    // Clicking the backdrop closes the menu
    MouseArea {
        anchors.fill: parent
        onClicked: menu.close()
    }

    FocusScope {
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: menu.close()

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 28

            // Session statistics
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 12
                opacity: menu.shown ? 1 : 0
                Behavior on opacity {
                    NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic }
                }

                StatTile {
                    label: "Peak CPU"
                    value: Math.round(SystemStats.cpuPeak) + "%"
                }
                StatTile {
                    label: "Avg CPU"
                    value: Math.round(SystemStats.cpuAvg) + "%"
                }
                StatTile {
                    label: "RAM now"
                    value: SystemStats.ramUsedGb.toFixed(1) + " / " + SystemStats.ramTotalGb.toFixed(1) + " GB"
                }
                StatTile {
                    label: "Peak RAM"
                    value: Math.round(SystemStats.ramPeakPercent) + "%"
                }
                StatTile {
                    label: "Session"
                    value: SystemStats.formatDuration(SystemStats.sessionSeconds)
                }
                StatTile {
                    label: "CPU alerts"
                    value: SystemStats.cpuAlerts.toString()
                }
            }

            // Action cards
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 24

                Repeater {
                    model: menu.actions

                    delegate: Rectangle {
                        id: card
                        required property var modelData

                        width: 130
                        height: 130
                        radius: 20
                        color: area.containsMouse ? Theme.surfaceHi : Theme.surface
                        border.color: area.containsMouse ? modelData.color : Theme.border
                        border.width: 1

                        opacity: menu.shown ? 1 : 0
                        scale: menu.shown ? (area.containsMouse ? 1.06 : 1) : 0.7

                        Behavior on opacity {
                            NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic }
                        }
                        Behavior on scale {
                            NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutBack }
                        }
                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 10

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: card.modelData.icon
                                color: card.modelData.color
                                font.family: Theme.fontFamily
                                font.pixelSize: 36
                                scale: area.containsMouse ? 1.15 : 1

                                Behavior on scale {
                                    NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutBack }
                                }
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: card.modelData.label
                                color: Theme.text
                                font.family: Theme.fontFamily
                                font.pixelSize: 14
                            }
                        }

                        MouseArea {
                            id: area
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: menu.run(card.modelData.cmd)
                        }
                    }
                }
            }
        }
    }
}
