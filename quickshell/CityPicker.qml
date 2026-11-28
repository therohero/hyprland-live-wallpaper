import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

// City selection for the weather: type to search (Open-Meteo geocoding), pick a result.
PanelWindow {
    id: picker

    signal closeRequested()

    property bool shown: false
    property var results: []
    property string searchStatus: "Type a city name"

    onVisibleChanged: {
        shown = visible
        if (visible) {
            input.text = ""
            results = []
            searchStatus = "Type a city name"
            input.forceActiveFocus()
        }
    }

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

    function close() {
        shown = false
        closeTimer.restart()
    }

    function choose(r) {
        RainState.setLocation(r.name, r.latitude, r.longitude)
        close()
    }

    Timer {
        id: closeTimer
        interval: Theme.animMed
        onTriggered: picker.closeRequested()
    }

    // Debounce typing before hitting the API
    Timer {
        id: debounce
        interval: 300
        onTriggered: {
            const q = input.text.trim()
            if (q.length < 2) {
                picker.results = []
                picker.searchStatus = "Type a city name"
                return
            }
            search.running = false
            search.query = q
            search.running = true
            picker.searchStatus = "Searching…"
        }
    }

    CitySearch {
        id: search
        onFound: list => {
            picker.results = list
            picker.searchStatus = list.length > 0 ? "" : "No cities found"
            listView.currentIndex = 0
        }
        onFailed: picker.searchStatus = "Search failed (offline?)"
    }

    MouseArea {
        anchors.fill: parent
        onClicked: picker.close()
    }

    ThemedCard {
        id: card
        anchors.centerIn: parent
        width: 420
        height: col.implicitHeight + 48

        opacity: picker.shown ? 1 : 0
        scale: picker.shown ? 1 : 0.9
        Behavior on opacity {
            NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutBack }
        }

        // Swallow clicks so the backdrop doesn't close the picker
        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: col
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 16 }
            spacing: 12

            Text {
                text: "  Weather city  ·  now: " + RainState.city
                color: BarStyle.muted
                font.family: Theme.fontFamily
                font.pixelSize: 12
            }

            Rectangle {
                Layout.fillWidth: true
                height: 38
                radius: 19
                color: BarStyle.surface
                border.color: input.activeFocus ? BarStyle.accent : BarStyle.ridge
                border.width: 1

                TextInput {
                    id: input
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    verticalAlignment: TextInput.AlignVCenter
                    color: BarStyle.text
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    clip: true
                    selectByMouse: true

                    onTextChanged: debounce.restart()
                    Keys.onEscapePressed: picker.close()
                    Keys.onDownPressed: listView.incrementCurrentIndex()
                    Keys.onUpPressed: listView.decrementCurrentIndex()
                    Keys.onReturnPressed: {
                        if (picker.results.length > 0)
                            picker.choose(picker.results[listView.currentIndex])
                    }
                }
            }

            Text {
                visible: picker.searchStatus !== ""
                text: picker.searchStatus
                color: BarStyle.muted
                font.family: Theme.fontFamily
                font.pixelSize: 12
            }

            ListView {
                id: listView
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(contentHeight, 320)
                visible: picker.results.length > 0
                clip: true
                spacing: 4
                model: picker.results
                currentIndex: 0

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index

                    width: ListView.view.width
                    height: 44
                    radius: 22
                    color: (area.containsMouse || ListView.isCurrentItem) ? BarStyle.surfaceHi : "transparent"

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 18
                        spacing: 2

                        Text {
                            text: row.modelData.name
                            color: BarStyle.text
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                        }
                        Text {
                            text: [row.modelData.admin1, row.modelData.country].filter(s => s).join(", ")
                            color: BarStyle.muted
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                        }
                    }

                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: picker.choose(row.modelData)
                    }
                }
            }
        }
    }
}
