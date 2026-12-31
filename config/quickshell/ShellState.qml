pragma Singleton
import Quickshell
import QtQuick

Singleton {
    id: root

    property string open: ""
    property bool panelCancel: false
    property bool stats: false

    readonly property var panels: ["control-center", "wallpaper", "settings", "notifications", "launcher", "vpn", "overview", "power"]

    function hidePanels() {
        root.panelCancel = true
        root.open = ""
    }

    function toggle(name) {
        if (name === "stats") {
            root.stats = !root.stats
            return
        }
        if (!panels.includes(name))
            return
        root.panelCancel = false
        root.open = root.open === name ? "" : name
    }

    function show(name) {
        if (panels.includes(name)) {
            root.panelCancel = false
            root.open = name
        }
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
}
