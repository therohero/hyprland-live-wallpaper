import QtQuick

// Hover the left mountain to read the exact memory use behind its snow line.
Item {
    width: 280
    height: 125

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
    }

    Rectangle {
        visible: area.containsMouse
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.top
        width: label.implicitWidth + 24
        height: label.implicitHeight + 16
        radius: height / 2
        color: BarStyle.surface

        Text {
            id: label
            anchors.centerIn: parent
            color: BarStyle.text
            font.family: Theme.fontFamily
            font.pixelSize: 13
            text: "RAM  " + SystemStats.ramUsedGb.toFixed(1) + " / " + SystemStats.ramTotalGb.toFixed(1)
                + " GB  (" + Math.round(SystemStats.ramPercent) + "%)"
        }
    }
}
