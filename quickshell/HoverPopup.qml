import Quickshell
import QtQuick
import QtQuick.Layouts

// A card that opens above a bar item while the pointer is on the item or on the card.
PopupWindow {
    id: popup

    required property Item target
    property bool targetHovered: false
    property bool busy: false       // keeps it open, e.g. while dragging a slider
    property bool blocked: false    // forces it closed, e.g. while a menu is open
    default property alias content: row.data

    readonly property bool wanted: !blocked && (targetHovered || over.hovered || busy)
    property bool open: false

    onWantedChanged: {
        if (wanted) {
            closing.stop();
            open = true;
        } else if (blocked) {
            open = false;
        } else {
            closing.restart();
        }
    }
    // short delay so the pointer can travel from the icon to the card
    Timer {
        id: closing
        interval: 300
        onTriggered: popup.open = false
    }

    visible: open
    color: "transparent"
    anchor.item: target
    anchor.edges: Edges.Top
    anchor.gravity: Edges.Top
    implicitWidth: card.width
    implicitHeight: card.height + 10

    Item {
        anchors.fill: parent
        HoverHandler { id: over }

        Rectangle {
            id: card
            width: popup.target.width    // exactly as wide as the icon button
            height: row.implicitHeight + 28
            radius: width / 2
            color: BarStyle.surface

            RowLayout {
                id: row
                anchors.centerIn: parent
                spacing: 8
            }
        }
    }
}
