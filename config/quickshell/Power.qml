import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: root
    visible: ShellState.open === "power"
    focusable: true
    exclusiveZone: 0
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.namespace: "qs-power"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    Item {
        id: keys
        focus: true
        Keys.onEscapePressed: ShellState.hidePanels()
        Keys.onLeftPressed: sel = (sel + actions.length - 1) % actions.length
        Keys.onRightPressed: sel = (sel + 1) % actions.length
        Keys.onTabPressed: sel = (sel + 1) % actions.length
        Keys.onReturnPressed: act(sel)
        Keys.onPressed: event => {
            if (event.key >= Qt.Key_1 && event.key <= Qt.Key_4)
                act(event.key - Qt.Key_1)
        }
    }

    property int sel: 2
    property string bg: ""

    readonly property var actions: [
        { label: "Shutdown", icon: "system-shutdown-symbolic", cmd: ["systemctl", "poweroff"] },
        { label: "Reboot", icon: "system-reboot-symbolic", cmd: ["systemctl", "reboot"] },
        { label: "Lock", icon: "system-lock-screen-symbolic", cmd: null },
        { label: "Sleep", icon: "weather-clear-night-symbolic", cmd: ["systemctl", "suspend"] }
    ]

    function act(index) {
        const item = actions[index]
        if (!item)
            return
        ShellState.hidePanels()
        if (item.label === "Lock")
            ShellState.script("lock.sh")
        else if (item.cmd)
            ShellState.run(item.cmd)
    }

    function loadBg() {
        bgProc.running = true
    }

    onVisibleChanged: {
        if (!visible)
            return
        sel = 2
        loadBg()
        keys.forceActiveFocus()
    }


    Process {
        id: bgProc
        command: ["bash", Theme.scripts + "/power-bg.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim()
                if (path)
                    root.bg = path
            }
        }
    }

    Image {
        anchors.fill: parent
        source: root.bg ? ("file://" + root.bg) : ""
        fillMode: Image.PreserveAspectCrop
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(Theme.background.r, Theme.background.g, Theme.background.b, 0.34)
        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.hidePanels()
        }
    }

    Column {
        anchors.centerIn: parent
        spacing: 10

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(Sys.now, "hh:mm")
            color: Theme.foreground
            font.family: Theme.font
            font.weight: Font.Light
            font.pixelSize: 84
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(Sys.now, "dddd, MMMM dd").toUpperCase()
            color: Theme.color5
            font.family: Theme.font
            font.pixelSize: 13
            font.letterSpacing: 3
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: {
                const hour = Sys.now.getHours()
                if (hour < 5) return "Good Night"
                if (hour < 12) return "Good Morning"
                if (hour < 18) return "Good Afternoon"
                return "Good Evening"
            }
            color: Theme.color4
            font.family: Theme.font
            font.pixelSize: 12
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 18
            topPadding: 12
            Repeater {
                model: root.actions
                Column {
                    spacing: 10
                    Rectangle {
                        width: 112
                        height: 112
                        radius: 22
                        color: Qt.rgba(Theme.background.r, Theme.background.g, Theme.background.b, 0.72)
                        Column {
                            anchors.centerIn: parent
                            spacing: 10
                            Image {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 26
                                height: 26
                                source: Quickshell.iconPath(modelData.icon, true)
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.label
                                color: Theme.foreground
                                font.family: Theme.font
                                font.pixelSize: 13
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: root.sel = index
                            onClicked: root.act(index)
                        }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: root.sel === index
                        text: "────"
                        color: Theme.foreground
                        font.family: Theme.font
                        font.pixelSize: 9
                    }
                }
            }
        }
    }
}
