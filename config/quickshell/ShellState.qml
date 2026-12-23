pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property string open: ""
    property bool overlay: false
    property bool overlayWanted: false

    readonly property var panels: ["control-center", "wallpaper", "settings", "notifications", "launcher", "vpn", "overview", "power"]

    function hidePanels() {
        root.open = ""
    }

    function toggle(name) {
        if (!panels.includes(name))
            return
        root.open = root.open === name ? "" : name
    }

    function show(name) {
        if (panels.includes(name))
            root.open = name
    }

    function setOverlay(on) {
        root.overlayWanted = on
        root.overlay = on
    }

    function run(args) {
        Quickshell.execDetached(args)
    }

    function script(name, extra) {
        const cmd = ["bash", Theme.scripts + "/" + name]
        if (extra)
            cmd.push(...extra)
        Quickshell.execDetached(cmd)
    }

    function python(name, extra) {
        const cmd = ["python3", Theme.scripts + "/" + name]
        if (extra)
            cmd.push(...extra)
        Quickshell.execDetached(cmd)
    }

    FileView {
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/desk-overlay"
        watchChanges: true
        onLoadedChanged: if (loaded) applyDesk()
        onFileChanged: {
            reload()
            applyDesk()
        }
        function applyDesk() {
            const on = text().trim() !== "0" && text().trim() !== ""
            ShellState.overlayWanted = on
            ShellState.overlay = on
        }
    }
}
