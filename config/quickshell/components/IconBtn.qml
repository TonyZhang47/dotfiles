import QtQuick
import ".."

Rectangle {
    id: root
    property string icon: ""
    property bool on: false
    property int pixelSize: 16
    signal clicked()

    implicitWidth: 48
    implicitHeight: 40
    radius: 10
    color: on ? Theme.mix(Theme.background, Theme.color5, 70) : Theme.mix(Theme.background, Theme.color1, 88)

    Text {
        anchors.centerIn: parent
        text: root.icon
        color: Theme.color6
        font.family: Theme.font
        font.bold: true
        font.pixelSize: root.pixelSize
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
        onContainsMouseChanged: parent.color = containsMouse
            ? Theme.mix(Theme.background, Theme.color1, 70)
            : (root.on ? Theme.mix(Theme.background, Theme.color5, 70) : Theme.mix(Theme.background, Theme.color1, 88))
    }
}
