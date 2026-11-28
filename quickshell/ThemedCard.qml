import QtQuick
import QtQuick.Shapes

// A card in the style of the wallpaper: dark shore, ridge border, a little mountain
// range along the foot and the sun (or moon) in the corner. Colours follow the sky.
Rectangle {
    id: card
    radius: 18
    color: BarStyle.bg
    border.color: BarStyle.ridge
    border.width: 2

    Shape {
        id: range
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 16; bottomMargin: 2 }
        height: 22
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillColor: BarStyle.ridge
            PathPolyline {
                path: [[0, 1], [0.1, 0.55], [0.17, 0.75], [0.3, 0.1], [0.42, 0.8], [0.52, 0.6], [0.6, 0.85],
                       [0.74, 0.25], [0.84, 0.7], [0.91, 0.5], [1, 1], [0, 1]]
                      .map(p => Qt.point(p[0] * range.width, p[1] * range.height))
            }
        }
    }
    Rectangle {
        anchors { top: parent.top; right: parent.right; margins: 16 }
        width: 16
        height: 16
        radius: 8
        color: BarStyle.accent
    }
}
