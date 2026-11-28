import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

// Small popup above the bar's weather icon: weather effects on/off, city.
PanelWindow {
    id: menu

    signal closeRequested()
    signal cityRequested()

    property real centerX: 0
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
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    function close() {
        shown = false
        closeTimer.restart()
    }

    Timer {
        id: closeTimer
        interval: Theme.animMed
        onTriggered: menu.closeRequested()
    }

    // click anywhere outside the card to close
    MouseArea {
        anchors.fill: parent
        onClicked: menu.close()
    }

    Rectangle {
        id: card
        width: 240
        height: col.implicitHeight + 24
        x: Math.max(8, Math.min(menu.width - width - 8, menu.centerX - width / 2))
        y: menu.height - Theme.barHeight - height - 8
        radius: 16
        color: Theme.surface
        border.color: Theme.border
        border.width: 1

        opacity: menu.shown ? 1 : 0
        transform: Translate {
            y: menu.shown ? 0 : 12
            Behavior on y {
                NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutCubic }
            }
        }
        Behavior on opacity {
            NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic }
        }

        Keys.onEscapePressed: menu.close()
        focus: true

        // swallow clicks so the backdrop doesn't close the menu
        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: col
            anchors.fill: parent
            anchors.margins: 12
            spacing: 6

            Text {
                text: "  " + RainState.condition.charAt(0).toUpperCase() + RainState.condition.slice(1) + " in " + RainState.city
                color: Theme.muted
                font.family: Theme.fontFamily
                font.pixelSize: 12
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            ToggleRow {
                label: "Desktop sound"
                checked: RainState.sound
                onToggled: RainState.sound = !RainState.sound
            }

            ToggleRow {
                label: "Weather effects"
                checked: RainState.enabled
                onToggled: RainState.enabled = !RainState.enabled
            }

            Rectangle {
                Layout.fillWidth: true
                height: 34
                radius: 10
                color: cityArea.containsMouse ? Theme.surfaceHi : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10

                    Text {
                        text: "City"
                        color: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: RainState.city + "  "
                        color: Theme.accent
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                    }
                }

                MouseArea {
                    id: cityArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: menu.cityRequested()
                }
            }
        }
    }

    component ToggleRow: Rectangle {
        id: row
        property string label
        property bool checked
        signal toggled()

        Layout.fillWidth: true
        height: 34
        radius: 10
        color: rowArea.containsMouse ? Theme.surfaceHi : "transparent"

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10

            Text {
                text: row.label
                color: Theme.text
                font.family: Theme.fontFamily
                font.pixelSize: 13
            }
            Item { Layout.fillWidth: true }

            Rectangle {
                implicitWidth: 34
                implicitHeight: 18
                radius: 9
                color: row.checked ? Theme.accent : Theme.bg
                border.color: Theme.border
                border.width: 1
                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }

                Rectangle {
                    width: 12
                    height: 12
                    radius: 6
                    y: 3
                    x: row.checked ? parent.width - width - 3 : 3
                    color: row.checked ? Theme.bg : Theme.muted
                    Behavior on x {
                        NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                    }
                }
            }
        }

        MouseArea {
            id: rowArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: row.toggled()
        }
    }
}
