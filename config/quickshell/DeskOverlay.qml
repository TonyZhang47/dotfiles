import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root
    visible: ShellState.overlay
    focusable: false
    exclusiveZone: 0
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.namespace: "qs-overlay"
    WlrLayershell.layer: WlrLayer.Overlay
    mask: Region {}

    property real shown: ShellState.overlay ? 1 : 0

    Behavior on shown {
        NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
    }

    onVisibleChanged: shown = visible ? 1 : 0

    Column {
        anchors.centerIn: parent
        spacing: 4
        opacity: root.shown

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDate(Sys.now, "dddd").toUpperCase()
            color: Theme.foreground
            opacity: 0.82
            font.family: Theme.font
            font.weight: Font.Light
            font.pixelSize: 22
            font.letterSpacing: 8
            style: Text.Outline
            styleColor: "#aa000000"
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            Text {
                text: Qt.formatTime(Sys.now, "hh:mm")
                color: Theme.foreground
                font.family: Theme.font
                font.weight: Font.Light
                font.pixelSize: 108
                style: Text.Outline
                styleColor: "#aa000000"
            }
            Text {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 18
                text: Qt.formatTime(Sys.now, ":ss")
                color: Theme.foreground
                font.family: Theme.font
                font.weight: Font.Light
                font.pixelSize: 32
                style: Text.Outline
                styleColor: "#aa000000"
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDate(Sys.now, "MMMM d")
            color: Theme.foreground
            opacity: 0.78
            font.family: Theme.font
            font.weight: Font.Light
            font.pixelSize: 16
            font.letterSpacing: 3
            style: Text.Outline
            styleColor: "#aa000000"
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 28
            topPadding: 32

            Column {
                Text {
                    anchors.right: parent.right
                    text: Sys.weather.temp_c || "--"
                    color: Theme.foreground
                    font.family: Theme.font
                    font.pixelSize: 28
                    style: Text.Outline
                    styleColor: "#aa000000"
                }
                Text {
                    anchors.right: parent.right
                    text: Sys.weather.text || ""
                    color: Theme.color7
                    font.family: Theme.font
                    font.pixelSize: 14
                    style: Text.Outline
                    styleColor: "#aa000000"
                }
                Text {
                    anchors.right: parent.right
                    text: Sys.weather.city || ""
                    color: Theme.color7
                    font.family: Theme.font
                    font.pixelSize: 14
                    style: Text.Outline
                    styleColor: "#aa000000"
                }
            }

            Column {
                spacing: 4
                anchors.verticalCenter: parent.verticalCenter
                Text { text: "CPU: " + Sys.cpu + "%"; color: Theme.foreground; font.family: Theme.font; font.pixelSize: 16; style: Text.Outline; styleColor: "#aa000000" }
                Text { text: "RAM: " + Sys.memory + "%"; color: Theme.foreground; font.family: Theme.font; font.pixelSize: 16; style: Text.Outline; styleColor: "#aa000000" }
                Text { text: "Disk: " + Sys.disk + "%"; color: Theme.foreground; font.family: Theme.font; font.pixelSize: 16; style: Text.Outline; styleColor: "#aa000000" }
                Text { text: "Battery: " + Sys.battery + "%"; color: Theme.foreground; font.family: Theme.font; font.pixelSize: 16; style: Text.Outline; styleColor: "#aa000000" }
            }
        }
    }

    Timer {
        interval: 16
        running: root.visible
        repeat: true
        onTriggered: Sys.now = new Date()
    }
}
