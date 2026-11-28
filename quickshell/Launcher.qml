import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

// App launcher: fuzzy-ish name search over installed desktop entries.
// Opened with: qs ipc call launcher toggle
PanelWindow {
    id: launcher

    property bool open: false
    property bool shown: false
    property var results: []
    property int selected: 0

    visible: open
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

    function updateResults() {
        const q = search.text.trim().toLowerCase()
        const all = Array.from(DesktopEntries.applications.values)
        const matches = all.filter(e => e.name && !e.noDisplay
            && (q === "" || e.name.toLowerCase().includes(q)))
        matches.sort((a, b) => {
            const aPrefix = a.name.toLowerCase().startsWith(q) ? 0 : 1
            const bPrefix = b.name.toLowerCase().startsWith(q) ? 0 : 1
            return aPrefix - bPrefix || a.name.localeCompare(b.name)
        })
        results = matches.slice(0, 8)
        selected = 0
    }

    function show() {
        hideTimer.stop()
        search.text = ""
        updateResults()
        open = true
        shown = true
        focusTimer.restart()
    }

    function hide() {
        shown = false
        hideTimer.restart()
    }

    function toggle() {
        if (open && shown) hide()
        else show()
    }

    function launch(entry) {
        if (!entry) return
        hide()
        entry.execute()
    }

    Timer {
        id: hideTimer
        interval: Theme.animFast
        onTriggered: launcher.open = false
    }

    Timer {
        id: focusTimer
        interval: 30
        onTriggered: search.forceActiveFocus()
    }

    // click outside to close
    MouseArea {
        anchors.fill: parent
        onClicked: launcher.hide()
    }

    // Panel
    ThemedCard {
        id: panel
        anchors.centerIn: parent
        width: 540
        height: column.implicitHeight + 48

        // swallow clicks so the card itself doesn't close the launcher
        MouseArea { anchors.fill: parent }

        opacity: launcher.shown ? 1 : 0
        scale: launcher.shown ? 1 : 0.92

        Behavior on opacity {
            NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutBack }
        }

        ColumnLayout {
            id: column
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 16 }
            spacing: 8

            Text {
                text: "Applications"
                color: BarStyle.muted
                font.family: Theme.fontFamily
                font.pixelSize: 12
            }

            // Search field
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 42
                radius: 21
                color: BarStyle.surface
                border.color: search.activeFocus ? BarStyle.accent : BarStyle.ridge
                border.width: 1

                Behavior on border.color {
                    ColorAnimation { duration: Theme.animFast }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10

                    Text {
                        text: "\uf002"
                        color: BarStyle.accent
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                    }

                    TextInput {
                        id: search
                        Layout.fillWidth: true
                        color: BarStyle.text
                        selectionColor: BarStyle.accent
                        selectedTextColor: BarStyle.bg
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        focus: true

                        onTextChanged: launcher.updateResults()

                        Keys.onDownPressed: launcher.selected = Math.min(launcher.selected + 1, launcher.results.length - 1)
                        Keys.onUpPressed: launcher.selected = Math.max(launcher.selected - 1, 0)
                        Keys.onReturnPressed: launcher.launch(launcher.results[launcher.selected])
                        Keys.onEnterPressed: launcher.launch(launcher.results[launcher.selected])
                        Keys.onEscapePressed: launcher.hide()
                    }
                }
            }

            // Results
            Repeater {
                model: launcher.results

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index

                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    radius: 22
                    color: launcher.selected === row.index ? BarStyle.surfaceHi : "transparent"

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    // Slide in when the panel opens
                    transform: Translate {
                        x: launcher.shown ? 0 : 24
                        Behavior on x {
                            NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic }
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 12

                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            radius: 13
                            color: launcher.selected === row.index ? BarStyle.bg : BarStyle.surface

                            Text {
                                anchors.centerIn: parent
                                text: row.modelData.name.charAt(0).toUpperCase()
                                color: BarStyle.accent2
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                font.bold: true
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: row.modelData.name
                            color: BarStyle.text
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: launcher.selected = row.index
                        onClicked: launcher.launch(row.modelData)
                    }
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                visible: launcher.results.length === 0
                text: "No applications found"
                color: BarStyle.muted
                font.family: Theme.fontFamily
                font.pixelSize: 13
            }
        }
    }
}
