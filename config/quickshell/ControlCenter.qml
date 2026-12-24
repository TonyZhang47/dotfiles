import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "components"

PanelWindow {
    id: root
    visible: ShellState.open === "control-center"
    focusable: true
    exclusiveZone: 0
    color: "transparent"
    implicitWidth: 720
    implicitHeight: card.implicitHeight + 8
    anchors.top: true
    anchors.right: true
    margins.top: 12
    margins.right: 12
    WlrLayershell.namespace: "quickshell"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    Item {
        id: keys
        focus: true
        Keys.onEscapePressed: ShellState.hidePanels()
    }

    readonly property var folders: [
        ["󰈙  Documents", Theme.home + "/Documents"],
        ["󰇚  Downloads", Theme.home + "/Downloads"],
        ["󰝚  Music", Theme.home + "/Music"],
        ["󰈔  Pictures", Theme.home + "/Pictures"],
        ["  ~/.config", Theme.home + "/.config"],
        ["󰉋  ~/.local", Theme.home + "/.local"]
    ]

    onVisibleChanged: if (visible) keys.forceActiveFocus()


    Column {
        id: card
        width: 720
        spacing: 10

        Rectangle {
            width: parent.width
            height: 76
            radius: 16
            color: Theme.background

            Row {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 12

                Row {
                    spacing: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 260
                    Text {
                        text: "󰔛"
                        color: Theme.color6
                        font.family: Theme.font
                        font.pixelSize: 28
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: Sys.uptime.hours + "h " + Sys.uptime.mins + "m"
                        color: Theme.color6
                        font.family: Theme.font
                        font.bold: true
                        font.pixelSize: 16
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Row {
                    spacing: 8
                    anchors.verticalCenter: parent.verticalCenter
                    Repeater {
                        model: [
                            { icon: "", cmd: () => ShellState.script("lock.sh") },
                            { icon: "󰒲", cmd: () => ShellState.run(["systemctl", "suspend"]) },
                            { icon: "󰜉", cmd: () => ShellState.run(["systemctl", "reboot"]) },
                            { icon: "󰐥", cmd: () => ShellState.run(["systemctl", "poweroff"]) }
                        ]
                        Rectangle {
                            width: 52
                            height: 52
                            radius: 14
                            color: Theme.mix(Theme.background, Theme.color3, 70)
                            Text {
                                anchors.centerIn: parent
                                text: modelData.icon
                                color: Theme.color7
                                font.family: Theme.font
                                font.pixelSize: 20
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: modelData.cmd()
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 48
            radius: 16
            color: Theme.background

            Row {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 4
                Repeater {
                    model: Sys.workspaces.list
                    Rectangle {
                        width: (parent.width - 36) / 10
                        height: 32
                        radius: 8
                        color: Sys.workspaces.active === modelData.id ? Theme.color7 : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            color: Sys.workspaces.active === modelData.id ? Theme.color0 : (modelData.occupied ? Theme.color5 : Theme.color4)
                            font.family: Theme.font
                            font.bold: true
                            font.pixelSize: 13
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ShellState.script("bar-workspace.sh", [String(modelData.id)])
                        }
                    }
                }
            }

            WheelHandler {
                onWheel: event => ShellState.script("bar-workspace.sh", ["scroll", event.angleDelta.y > 0 ? "up" : "down"])
            }
        }

        Row {
            width: parent.width
            spacing: 10

            Rectangle {
                width: (parent.width - 10) / 2
                height: 168
                radius: 16
                color: Theme.background

                Column {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 10

                    Row {
                        width: parent.width
                        spacing: 10
                        IconBtn {
                            width: 32
                            height: 32
                            icon: Sys.volumeIcon
                            onClicked: ShellState.script("pavucontrol.sh")
                        }
                        SliderBar {
                            width: parent.width - 42
                            anchors.verticalCenter: parent.verticalCenter
                            max: 101
                            value: Sys.volume
                            onMoved: next => {
                                Sys.volume = Math.round(next)
                                ShellState.run(["bash", "-c", "pactl set-sink-volume @DEFAULT_SINK@ " + Math.round(next) + "%; \"" + Theme.scripts + "/notify.sh\" --throttle volume Volume Volume " + Math.round(next) + "%"])
                            }
                        }
                    }

                    Row {
                        width: parent.width
                        spacing: 10
                        IconBtn { width: 32; height: 32; icon: "󰖨" }
                        SliderBar {
                            width: parent.width - 42
                            anchors.verticalCenter: parent.verticalCenter
                            max: 101
                            value: Sys.brightness
                            onMoved: next => {
                                Sys.brightness = Math.round(next)
                                ShellState.run(["bash", "-c", "brightnessctl s " + Math.round(next) + "%; \"" + Theme.scripts + "/notify.sh\" --throttle brightness Brightness Brightness " + Math.round(next) + "%"])
                            }
                        }
                    }

                    Row {
                        width: parent.width
                        spacing: 8
                        IconBtn { width: (parent.width - 32) / 5; icon: Sys.wifi; onClicked: ShellState.script("wifi-menu.sh") }
                        IconBtn { width: (parent.width - 32) / 5; icon: Sys.bluetooth; onClicked: ShellState.script("bluetuith.sh") }
                        IconBtn { width: (parent.width - 32) / 5; icon: Sys.idle ? "" : ""; on: Sys.idle; onClicked: ShellState.script("toggle-idle.sh") }
                        IconBtn { width: (parent.width - 32) / 5; icon: Sys.warm ? "󰖔" : "󰖙"; on: Sys.warm; onClicked: ShellState.script("toggle-warm-light.sh") }
                        IconBtn { width: (parent.width - 32) / 5; icon: ""; onClicked: ShellState.script("screenshot.sh") }
                    }
                }
            }

            Rectangle {
                width: (parent.width - 10) / 2
                height: 168
                radius: 16
                color: Theme.background

                Row {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 14

                    Rectangle {
                        width: 72
                        height: 72
                        radius: 12
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.mix(Theme.background, Theme.color1, 82)
                        clip: true
                        Image {
                            anchors.fill: parent
                            source: {
                                const cover = String(Sys.cover || "").trim()
                                if (!cover)
                                    return ""
                                if (cover.indexOf("https://") === 0 || cover.indexOf("http://") === 0 || cover.indexOf("file://") === 0)
                                    return cover
                                return "file://" + cover
                            }
                            fillMode: Image.PreserveAspectCrop
                            visible: Sys.cover !== ""
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: Sys.cover === ""
                            text: "󰝚"
                            color: Theme.color5
                            font.family: Theme.font
                            font.pixelSize: 22
                        }
                    }

                    Column {
                        width: parent.width - 86
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        Text {
                            width: parent.width
                            text: Sys.music || "Not playing"
                            elide: Text.ElideRight
                            color: Theme.color7
                            font.family: Theme.font
                            font.bold: true
                            font.pixelSize: 14
                        }
                        Text {
                            width: parent.width
                            text: Sys.artist || " "
                            elide: Text.ElideRight
                            color: Theme.color5
                            font.family: Theme.font
                            font.bold: true
                            font.pixelSize: 12
                        }
                        SliderBar {
                            width: parent.width
                            max: 101
                            value: Sys.seek
                            onMoved: next => ShellState.script("set-music-seek.sh", [String(Math.round(next))])
                        }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 18
                            Text {
                                text: ""
                                color: Theme.color6
                                font.family: Theme.font
                                font.pixelSize: 14
                                MouseArea { anchors.fill: parent; onClicked: ShellState.run(["playerctl", "previous"]) }
                            }
                            Text {
                                text: Sys.status === "Playing" ? "" : ""
                                color: Theme.color6
                                font.family: Theme.font
                                font.pixelSize: 14
                                MouseArea { anchors.fill: parent; onClicked: ShellState.run(["playerctl", "play-pause"]) }
                            }
                            Text {
                                text: ""
                                color: Theme.color6
                                font.family: Theme.font
                                font.pixelSize: 14
                                MouseArea { anchors.fill: parent; onClicked: ShellState.run(["playerctl", "next"]) }
                            }
                        }
                    }
                }
            }
        }

        Row {
            width: parent.width
            spacing: 10

            Rectangle {
                width: 220
                height: 168
                radius: 16
                color: Theme.background
                Column {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 2
                    Repeater {
                        model: root.folders
                        Text {
                            text: modelData[0]
                            color: Theme.color5
                            font.family: Theme.font
                            font.bold: true
                            font.pixelSize: 13
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ShellState.script("open.sh", ["xdg-open", modelData[1]])
                            }
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width - 230
                height: 168
                radius: 16
                color: Theme.background
                Column {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 16
                    Meter { width: parent.width; name: "TEMP"; value: Sys.temp; unit: "°"; bar: Theme.color7 }
                    Meter { width: parent.width; name: "HOME"; value: Sys.home; bar: Theme.color4 }
                    Meter { width: parent.width; name: "BAT"; value: Sys.battery; bar: Theme.color5 }
                }
            }
        }
    }
}
