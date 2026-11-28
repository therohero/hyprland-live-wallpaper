import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes
import QtQuick.Layouts

// Notifications are delivered by a bird flying from the top left to the top right.
// Click the landing spot to get them at once. Each toast fades after 5 seconds or when clicked.
Scope {
    id: post

    property var pending: []
    property bool flying: false     // bird on its way with a letter
    property bool leaving: false    // letter dropped, bird flies off
    property real progress: 0

    // Requires no other notification daemon (dunst, mako) to be running
    NotificationServer {
        onNotification: notification => {
            post.pending = post.pending.concat([{ title: notification.summary, detail: notification.body, app: notification.appName }])
            if (!post.flying) {
                post.leaving = false
                post.flying = true
                flight.restart()
            }
        }
    }

    function deliver() {
        if (!flying)
            return
        flight.stop()
        flying = false
        const mail = pending
        pending = []
        for (const m of mail)
            toasts.push(m.title, m.detail, m.app)
        leaving = true
        departure.restart()
    }

    NumberAnimation {
        id: flight
        target: post
        property: "progress"
        from: 0
        to: 1
        duration: 3500
        easing.type: Easing.InOutSine
        onFinished: post.deliver()
    }
    NumberAnimation {
        id: departure
        target: post
        property: "progress"
        to: 1.25
        duration: 900
        easing.type: Easing.InQuad
        onFinished: post.leaving = false
    }

    PanelWindow {
        id: sky
        visible: post.flying || post.leaving
        anchors { top: true; left: true; right: true }
        implicitHeight: 190
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-bird"
        // only the landing spot takes clicks, and only while a letter is on its way
        mask: Region { item: post.flying ? landing : null }

        Item {
            id: landing
            x: sky.width - 352
            y: 12
            width: 340
            height: 110

            Rectangle {   // the perch
                anchors.horizontalCenter: parent.horizontalCenter
                y: 92
                width: 120
                height: 7
                radius: 3.5
                color: "#6b4a3a"
                visible: post.flying
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: post.deliver()
            }
        }

        Item {
            id: bird
            readonly property real flap: Math.sin(post.progress * 70)
            x: -90 + post.progress * (sky.width - 92)
            y: 62 - 34 * Math.sin(Math.min(post.progress, 1) * Math.PI * 3) * (1 - Math.min(post.progress, 1))
               - Math.max(0, post.progress - 1) * 200

            // letter hanging below
            Rectangle {
                visible: post.flying
                x: -17; y: 20
                width: 34; height: 23
                radius: 3
                color: "#fdf3e1"
                border.color: "#2b1d45"
                border.width: 2
                Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 4; color: "#e9735f" }
            }
            Shape {
                preferredRendererType: Shape.CurveRenderer
                ShapePath {   // body, head and tail
                    strokeColor: "#fdf3e1"; strokeWidth: 2; fillColor: "#2b1d45"
                    PathSvg { path: "M-34,-4 L-18,0 Q-2,-10 14,-6 Q20,-16 30,-10 L42,-6 L30,-3 Q24,12 4,12 Q-10,12 -18,6 L-34,10 L-28,3 Z" }
                }
                ShapePath {   // wing
                    strokeColor: "#fdf3e1"; strokeWidth: 2; fillColor: "#4e2a66"
                    startX: -10; startY: 0
                    PathLine { x: -4; y: -30 * bird.flap }
                    PathLine { x: 14; y: 1 }
                    PathLine { x: -10; y: 0 }
                }
            }
            Rectangle { x: 25; y: -9; width: 3; height: 3; radius: 1.5; color: "#fdf3e1" }
        }
    }

PanelWindow {
    id: toasts

    property int counter: 0

    anchors {
        top: true
        right: true
    }
    margins {
        top: 12
        right: 12
    }
    implicitWidth: 340
    implicitHeight: col.implicitHeight
    exclusiveZone: 0
    color: "transparent"
    visible: items.count > 0

    WlrLayershell.layer: WlrLayer.Overlay

    ListModel {
        id: items
    }

    function push(title, detail, app) {
        counter += 1
        items.insert(0, {
            toastId: counter,
            title: title || app || "Notification",
            detail: detail || "",
            app: app || ""
        })
        while (items.count > 4)
            items.remove(items.count - 1)
    }

    function dismiss(id) {
        for (let i = 0; i < items.count; i++) {
            if (items.get(i).toastId === id) {
                items.remove(i)
                return
            }
        }
    }

    Column {
        id: col
        width: toasts.implicitWidth
        spacing: 8

        Repeater {
            model: items

            delegate: Rectangle {
                id: toast
                required property int toastId
                required property string title
                required property string detail
                required property string app

                property real slide: 40

                width: col.width
                height: content.implicitHeight + 40
                radius: 18
                color: BarStyle.bg
                border.color: BarStyle.ridge
                border.width: 2
                opacity: 0

                transform: Translate {
                    x: toast.slide
                    Behavior on x {
                        NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutBack }
                    }
                }
                Behavior on opacity {
                    NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic }
                }

                Component.onCompleted: {
                    opacity = 1
                    slide = 0
                }

                function fadeOut() {
                    opacity = 0
                    slide = 40
                    removal.start()
                }

                Timer {
                    id: life
                    interval: 5000
                    running: true
                    onTriggered: toast.fadeOut()
                }

                Timer {
                    id: removal
                    interval: Theme.animMed
                    onTriggered: toasts.dismiss(toast.toastId)
                }

                // little mountain range along the foot of the card
                Shape {
                    id: range
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 14; bottomMargin: 2 }
                    height: 16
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
                // sun (or moon)
                Rectangle {
                    anchors { top: parent.top; right: parent.right; margins: 12 }
                    width: 16
                    height: 16
                    radius: 8
                    color: BarStyle.accent
                }

                ColumnLayout {
                    id: content
                    anchors { top: parent.top; left: parent.left; right: parent.right; margins: 12; leftMargin: 16; rightMargin: 38 }
                    spacing: 4

                    Text {
                        visible: toast.app !== ""
                        text: toast.app
                        color: BarStyle.accent2
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                    }
                    Text {
                        Layout.fillWidth: true
                        text: toast.title
                        color: BarStyle.text
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        visible: toast.detail !== ""
                        text: toast.detail
                        color: BarStyle.muted
                        wrapMode: Text.WordWrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: toast.fadeOut()
                }
            }
        }
    }
}
}
