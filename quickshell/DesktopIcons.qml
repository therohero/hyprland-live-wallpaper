import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io

// Lightweight ~/Desktop icon grid, drawn inside Desktop.qml on top of the scene.
Item {
    id: win

    readonly property string dir: Quickshell.env("HOME") + "/Desktop"
    property var meta: ({})   // path -> {name, icon}

    FolderListModel {
        id: folder
        folder: "file://" + win.dir
        showDirs: true
        showDotAndDotDot: false
        showHidden: false
        sortField: FolderListModel.Name
        onCountChanged: reload.running = true
    }

    // Resolve Name=/Icon= of .desktop launchers
    Process {
        id: reload
        running: true
        command: ["sh", "-c",
            "for f in \"$HOME\"/Desktop/*.desktop; do [ -f \"$f\" ] || continue; " +
            "n=$(grep -m1 '^Name=' \"$f\" | cut -d= -f2-); i=$(grep -m1 '^Icon=' \"$f\" | cut -d= -f2-); " +
            "printf '%s\\t%s\\t%s\\n' \"$f\" \"$n\" \"$i\"; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = {}
                for (const line of text.split("\n")) {
                    const p = line.split("\t")
                    if (p.length >= 3) m[p[0]] = { name: p[1], icon: p[2] }
                }
                win.meta = m
            }
        }
    }

    function iconFor(path, isDir) {
        const m = meta[path]
        if (m && m.icon) {
            return m.icon.startsWith("/") ? "file://" + m.icon : Quickshell.iconPath(m.icon, "application-x-executable")
        }
        return Quickshell.iconPath(isDir ? "folder" : (path.endsWith(".desktop") ? "application-x-executable" : "text-x-generic"), true)
    }

    function open(path) {
        Quickshell.execDetached(path.endsWith(".desktop") ? ["gio", "launch", path] : ["xdg-open", path])
    }

    GridView {
        id: grid
        anchors { fill: parent; margins: 16 }
        flow: GridView.FlowTopToBottom
        cellWidth: 96
        cellHeight: 100
        interactive: false
        model: folder
        currentIndex: -1

        delegate: Item {
            id: cell
            required property string filePath
            required property string fileName
            required property bool fileIsDir
            required property int index
            width: grid.cellWidth
            height: grid.cellHeight
            readonly property var m: win.meta[filePath]

            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: 8
                color: Qt.rgba(1, 1, 1, ma.containsMouse ? 0.12 : 0)
                border.color: grid.currentIndex === cell.index ? Qt.rgba(1, 1, 1, 0.4) : "transparent"
            }
            Column {
                anchors.centerIn: parent
                spacing: 4
                Image {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 48; height: 48
                    sourceSize: Qt.size(96, 96)
                    source: win.iconFor(cell.filePath, cell.fileIsDir)
                    asynchronous: true
                }
                Text {
                    width: 88
                    horizontalAlignment: Text.AlignHCenter
                    text: (cell.m && cell.m.name) ? cell.m.name : cell.fileName
                    color: "white"
                    style: Text.Outline
                    styleColor: "#000000"
                    font.pixelSize: Theme.fontSize
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
            }
            MouseArea {
                id: ma
                anchors.fill: parent
                hoverEnabled: true
                onClicked: grid.currentIndex = cell.index
                onDoubleClicked: win.open(cell.filePath)
            }
        }
    }
}
