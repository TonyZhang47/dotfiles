import QtQuick
import ".."

Row {
    id: root
    property string name: ""
    property int value: 0
    property string unit: "%"
    property color bar: Theme.color6
    spacing: 10

    Text {
        width: 48
        text: root.name
        color: Theme.color5
        font.family: Theme.font
        font.bold: true
        font.pixelSize: 12
        anchors.verticalCenter: parent.verticalCenter
    }

    Rectangle {
        width: Math.max(80, root.width - 108)
        height: 8
        radius: 6
        color: Theme.mix(Theme.background, Theme.foreground, 70)
        anchors.verticalCenter: parent.verticalCenter

        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, root.value / 100))
            height: parent.height
            radius: 6
            color: root.bar
        }
    }

    Text {
        width: 40
        horizontalAlignment: Text.AlignRight
        text: root.value + root.unit
        color: Theme.color6
        font.family: Theme.font
        font.bold: true
        font.pixelSize: 12
        anchors.verticalCenter: parent.verticalCenter
    }
}
