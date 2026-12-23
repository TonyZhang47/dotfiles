import QtQuick
import ".."

Rectangle {
    id: root
    property bool on: false
    property string label: ""
    signal clicked()

    implicitWidth: textItem.implicitWidth + 24
    implicitHeight: 30
    radius: 15
    color: on ? Theme.color7 : Theme.mix(Theme.background, Theme.color1, 70)

    Text {
        id: textItem
        anchors.centerIn: parent
        text: root.label
        color: root.on ? Theme.color0 : Theme.color6
        font.family: Theme.font
        font.bold: true
        font.pixelSize: 13
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
