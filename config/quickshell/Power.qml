import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: root
    readonly property bool open: ShellState.open === "power"
    visible: open
    focusable: true
    exclusiveZone: 0
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.namespace: "qs-power"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    Item {
        id: keys
        focus: root.open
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
    property string wallpaper: ""

    readonly property string photo: {
        if (bg)
            return "file://" + bg
        if (wallpaper)
            return "file://" + wallpaper
        return ""
    }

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

    function stillPath(raw) {
        const path = String(raw || "").trim()
        if (!path)
            return ""
        const lower = path.toLowerCase()
        if (lower.endsWith(".mp4") || lower.endsWith(".webm") || lower.endsWith(".mkv") || lower.endsWith(".mov") || lower.endsWith(".gif")) {
            const slash = path.lastIndexOf("/")
            const dir = slash >= 0 ? path.slice(0, slash) : ""
            const file = slash >= 0 ? path.slice(slash + 1) : path
            const stem = file.replace(/\.[^.]+$/, "")
            return dir + "/preview-" + stem + ".jpg"
        }
        return path
    }

    onVisibleChanged: {
        if (!visible)
            return
        sel = 2
        loadBg()
        keys.forceActiveFocus()
    }

    Component.onCompleted: loadBg()

    FileView {
        path: (Quickshell.env("HOME") || "") + "/.config/wallpapers/.current"
        watchChanges: true
        onLoadedChanged: if (loaded) root.wallpaper = root.stillPath(text())
        onFileChanged: {
            reload()
            root.loadBg()
        }
        onAdapterUpdated: root.wallpaper = root.stillPath(text())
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

    Rectangle {
        anchors.fill: parent
        color: Theme.background
    }

    Image {
        anchors.fill: parent
        source: root.photo
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        cache: true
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
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: {
                                    if (modelData.label === "Shutdown") return "⏻"
                                    if (modelData.label === "Reboot") return "↻"
                                    if (modelData.label === "Lock") return ""
                                    return ""
                                }
                                color: Theme.foreground
                                font.family: Theme.font
                                font.pixelSize: 26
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
