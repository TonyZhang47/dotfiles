import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

ShellRoot {
    id: root

    ControlCenter {}
    Launcher {}
    Settings {}
    Notifications {}
    Wallpaper {}
    Overview {}
    Vpn {}
    Power {}
    DeskOverlay {}

    // Keep the overview wallpaper decoded so Super+Tab does not hitch on first paint.
    PanelWindow {
        id: wallWarm
        visible: true
        focusable: false
        exclusiveZone: 0
        color: "transparent"
        anchors { left: true; top: true }
        implicitWidth: 1
        implicitHeight: 1
        mask: Region {}
        WlrLayershell.namespace: "qs-wall-warm"
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        property string wallpaperPath: ""
        readonly property string wallpaperSource: {
            const raw = String(wallpaperPath || "").trim()
            if (!raw)
                return ""
            const lower = raw.toLowerCase()
            let path = raw
            if (lower.endsWith(".mp4") || lower.endsWith(".webm") || lower.endsWith(".mkv") || lower.endsWith(".mov") || lower.endsWith(".gif")) {
                const slash = raw.lastIndexOf("/")
                const dir = slash >= 0 ? raw.slice(0, slash) : ""
                const file = slash >= 0 ? raw.slice(slash + 1) : raw
                const stem = file.replace(/\.[^.]+$/, "")
                path = dir + "/preview-" + stem + ".jpg"
            }
            return "file://" + path + "?v=0"
        }

        FileView {
            path: (Quickshell.env("HOME") || "") + "/.config/wallpapers/.current"
            watchChanges: true
            onLoadedChanged: if (loaded) wallWarm.wallpaperPath = text().trim()
            onFileChanged: reload()
            Component.onCompleted: if (loaded) wallWarm.wallpaperPath = text().trim()
        }

        Image {
            width: 1
            height: 1
            source: wallWarm.wallpaperSource
            cache: true
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(2880, 1800)
        }
    }

    IpcHandler {
        target: "shell"

        function toggle(name: string): void {
            ShellState.toggle(name)
        }

        function hidePanels(): void {
            ShellState.hidePanels()
        }

        function overlayOn(): void {
            ShellState.setOverlay(true)
        }

        function overlayOff(): void {
            ShellState.setOverlay(false)
        }

        function homeShow(): void {}
        function deskHold(): void {}
        function deskShow(): void {}

        function open(): string {
            return ShellState.open
        }
    }

    FileView {
        id: ready
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/qs-ready"
        printErrors: false
        Component.onCompleted: {
            setText("1\n")
        }
    }

    Component.onCompleted: {
        const overlay = (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/desk-overlay"
        // overlay state is watched by State
    }
}
