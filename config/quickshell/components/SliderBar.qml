import QtQuick
import ".."

Item {
    id: root
    property real min: 0
    property real max: 100
    property real value: 0
    property real step: 1
    signal moved(real next)

    implicitHeight: 18

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 8
        radius: 6
        color: Theme.mix(Theme.background, Theme.foreground, 78)

        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, (root.value - root.min) / Math.max(0.001, root.max - root.min)))
            height: parent.height
            radius: 6
            color: Theme.mix(Theme.color5, Theme.foreground, 90)
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        function apply(x) {
            const ratio = Math.max(0, Math.min(1, x / width))
            let next = root.min + ratio * (root.max - root.min)
            if (root.step > 0)
                next = Math.round(next / root.step) * root.step
            root.moved(next)
        }
        onPressed: mouse => apply(mouse.x)
        onPositionChanged: mouse => {
            if (pressed)
                apply(mouse.x)
        }
    }
}
