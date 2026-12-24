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
    property date clock: new Date()
    property string bg: ""
    property string wallpaper: ""
    property string iconDir: ""
    property int iconStamp: 0
    readonly property int iconPx: Math.max(26, Math.round(26 * root.devicePixelRatio))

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

    function loadIcons() {
        iconProc.running = true
    }

    function iconSource(name) {
        if (!iconDir)
            return Quickshell.iconPath(name, true)
        return "file://" + iconDir + "/" + name + ".svg?v=" + iconStamp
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
        clock = new Date()
        loadBg()
        keys.forceActiveFocus()
    }

    Component.onCompleted: {
        loadBg()
        loadIcons()
    }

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

    FileView {
        path: Theme.config + "/colors.scss"
        watchChanges: true
        onFileChanged: {
            reload()
            root.loadIcons()
        }
    }

    Process {
        id: iconProc
        command: ["bash", Theme.scripts + "/power-icons.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim()
                if (path) {
                    root.iconDir = path
                    root.iconStamp += 1
                }
            }
        }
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

    readonly property var stats: [
        { label: "CPU", value: Sys.cpu },
        { label: "RAM", value: Sys.memory },
        { label: "Disk", value: Sys.disk },
        { label: "Battery", value: Sys.battery }
    ]
    readonly property int tile: 118
    readonly property int gap: 14
    readonly property int grid: tile * 4 + gap * 3
    readonly property color card: Qt.rgba(Theme.background.r, Theme.background.g, Theme.background.b, 0.84)

    Column {
        anchors.centerIn: parent
        spacing: 0

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDate(root.clock, "dddd").toUpperCase()
            color: Theme.foreground
            opacity: 0.72
            font.family: Theme.font
            font.weight: Font.Light
            font.pixelSize: 18
            font.letterSpacing: 10
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            topPadding: 6
            Text {
                text: Qt.formatTime(root.clock, "hh:mm")
                color: Theme.foreground
                font.family: Theme.font
                font.weight: Font.Light
                font.pixelSize: 112
            }
            Text {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 20
                text: Qt.formatTime(root.clock, ":ss.zzz")
                color: Theme.color6
                font.family: Theme.font
                font.weight: Font.Light
                font.pixelSize: 28
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDate(root.clock, "MMMM d")
            color: Theme.color6
            font.family: Theme.font
            font.weight: Font.Light
            font.pixelSize: 16
            font.letterSpacing: 3
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.grid
            spacing: 14
            topPadding: 34

            Rectangle {
                width: parent.width
                height: 64
                radius: 22
                color: root.card

                Text {
                    anchors.centerIn: parent
                    text: (Sys.weather.temp_c || "--") + "   ·   " + (Sys.weather.text || "") + "   ·   " + (Sys.weather.city || "")
                    color: Theme.foreground
                    font.family: Theme.font
                    font.weight: Font.Light
                    font.pixelSize: 18
                }
                MouseArea { anchors.fill: parent }
            }

            Row {
                width: parent.width
                spacing: root.gap
                Repeater {
                    model: root.stats
                    Rectangle {
                        width: root.tile
                        height: 96
                        radius: 22
                        color: root.card
                        MouseArea { anchors.fill: parent }

                        Column {
                            anchors.centerIn: parent
                            spacing: 7
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.label.toUpperCase()
                                color: Theme.color5
                                font.family: Theme.font
                                font.pixelSize: 11
                                font.letterSpacing: 2
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.value + "%"
                                color: Theme.foreground
                                font.family: Theme.font
                                font.weight: Font.Light
                                font.pixelSize: 26
                            }
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 68
                                height: 4
                                radius: 2
                                color: Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.16)
                                Rectangle {
                                    width: parent.width * Math.max(0, Math.min(1, modelData.value / 100))
                                    height: parent.height
                                    radius: 2
                                    color: Theme.color6
                                }
                            }
                        }
                    }
                }
            }

            Row {
                width: parent.width
                spacing: root.gap
                topPadding: 10
                Repeater {
                    model: root.actions
                    Rectangle {
                        width: root.tile
                        height: 112
                        radius: 22
                        color: Qt.rgba(Theme.background.r, Theme.background.g, Theme.background.b, root.sel === index ? 0.94 : 0.84)
                        border.width: root.sel === index ? 1 : 0
                        border.color: Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.32)
                        Column {
                            anchors.centerIn: parent
                            spacing: 10
                            Item {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 26
                                height: 26
                                Image {
                                    anchors.centerIn: parent
                                    width: 26
                                    height: 26
                                    source: root.iconSource(modelData.icon)
                                    sourceSize: Qt.size(root.iconPx, root.iconPx)
                                    fillMode: Image.PreserveAspectFit
                                    horizontalAlignment: Image.AlignHCenter
                                    verticalAlignment: Image.AlignVCenter
                                    smooth: true
                                    mipmap: false
                                }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.label
                                color: Theme.foreground
                                font.family: Theme.font
                                font.pixelSize: 13
                                horizontalAlignment: Text.AlignHCenter
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: root.sel = index
                            onClicked: root.act(index)
                        }
                    }
                }
            }
        }
    }

    Timer {
        interval: 16
        running: root.open
        repeat: true
        onTriggered: root.clock = new Date()
    }
}
