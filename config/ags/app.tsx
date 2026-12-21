import GLib from "gi://GLib?version=2.0"
import Gio from "gi://Gio?version=2.0"
import app from "ags/gtk4/app"
import { exec } from "ags/process"
import { monitorFile, readFile, writeFile } from "ags/file"
import { CONFIG } from "./lib"
import { ControlCenter } from "./widget/control-center"
import { Desktop, setDeskHold, setDeskShow, setHomeShow, setOverlay } from "./widget/desktop"
import { Launcher } from "./widget/launcher"
import { Power, powerOpen, setPower } from "./widget/power"
import { Notifications } from "./widget/notifications"
import { Settings } from "./widget/settings"
import { Wallpaper, restoreWallpaperScroll, wallpaperScrollY } from "./widget/wallpaper"
import { Vpn } from "./widget/vpn"

const WINDOWS = ["control-center", "wallpaper", "settings", "notifications", "launcher", "vpn"] as const
const RUN = GLib.get_user_runtime_dir()
const TOGGLE = `${RUN}/ags-toggle`
const READY = `${RUN}/ags-ready`

let cssTimer = 0
let cssScroll = 0

function compileCss() {
    // colors.scss is rewritten on every wallpaper. Capture the list position
    // before the style reload, which otherwise clamps the scroller to the top.
    if (!cssTimer) cssScroll = wallpaperScrollY()
    if (cssTimer) GLib.source_remove(cssTimer)
    cssTimer = GLib.timeout_add(GLib.PRIORITY_DEFAULT, 80, () => {
        cssTimer = 0
        try {
            exec(["sass", `${CONFIG}/style.scss`, `${CONFIG}/style.css`])
            app.apply_css(`${CONFIG}/style.css`, true)
            restoreWallpaperScroll(cssScroll)
        } catch (err) {
            printerr(`ags css: ${err}`)
        }
        return GLib.SOURCE_REMOVE
    })
}

function hidePanels() {
    setPower(false)
    for (const name of WINDOWS) {
        const win = app.get_window(name)
        if (win) win.visible = false
    }
}

function toggleNamed(name: string) {
    if (name === "power") {
        const next = !powerOpen()
        setPower(next)
        if (next) {
            for (const other of WINDOWS) {
                const w = app.get_window(other)
                if (w) w.visible = false
            }
        }
        return
    }
    if (!WINDOWS.includes(name as (typeof WINDOWS)[number])) return
    const win = app.get_window(name)
    if (!win) return
    const next = !win.visible
    win.visible = next
    if (next) {
        setPower(false)
        for (const other of WINDOWS) {
            if (other === name) continue
            const w = app.get_window(other)
            if (w) w.visible = false
        }
    }
}

function anyFullscreen() {
    try {
        const clients = JSON.parse(exec(["hyprctl", "clients", "-j"]))
        const active = JSON.parse(exec(["hyprctl", "activeworkspace", "-j"]))
        const activeId = active?.id
        return (
            Array.isArray(clients) &&
            clients.some(
                (c: { fullscreen?: number; workspace?: { id?: number } }) =>
                    c?.fullscreen === 2 && (activeId == null || c?.workspace?.id === activeId),
            )
        )
    } catch {
        return false
    }
}

// mapping under a real fullscreen sticks the layer at alpha 0
function revealHome(left: number) {
    if (anyFullscreen()) {
        if (left <= 0) return
        GLib.timeout_add(GLib.PRIORITY_DEFAULT, 400, () => {
            revealHome(left - 1)
            return GLib.SOURCE_REMOVE
        })
        return
    }
    setHomeShow()
}

let lastToken = ""

function applyToggleFile() {
    try {
        const raw = readFile(TOGGLE).trim()
        const [name, token] = raw.split(/\s+/, 2)
        if (!name) return
        if (token && token === lastToken) return
        lastToken = token || raw
        toggleNamed(name)
    } catch {
        // file missing on first boot
    }
}

app.start({
    css: `${CONFIG}/style.css`,
    requestHandler(argv, res) {
        if (argv.includes("overlay-on")) setOverlay(true)
        else if (argv.includes("overlay-off")) setOverlay(false)
        else if (argv.includes("home-show")) setHomeShow()
        else if (argv.includes("desk-hold")) setDeskHold()
        else if (argv.includes("desk-show")) setDeskShow()
        else if (argv.includes("hide-panels")) hidePanels()
        else {
            const name = argv.find((a) => a === "power" || WINDOWS.includes(a as (typeof WINDOWS)[number]))
            if (name) toggleNamed(name)
        }
        res("ok")
    },
    main() {
        compileCss()
        monitorFile(`${CONFIG}/colors.scss`, () => compileCss())
        ControlCenter()
        Wallpaper()
        Settings()
        Notifications()
        Launcher()
        Vpn()
        Power()
        Desktop()
        try {
            writeFile(TOGGLE, ".\n")
        } catch {
            // runtime dir should exist
        }
        monitorFile(TOGGLE, (_file, event) => {
            if (
                event === Gio.FileMonitorEvent.CHANGES_DONE_HINT ||
                event === Gio.FileMonitorEvent.CHANGES
            ) {
                applyToggleFile()
            }
        })
        try {
            writeFile(READY, "1")
        } catch {
            // toggle.sh waits for this file
        }
        // The permanent set is saved and left off (SHOW_HOME in desktop.tsx).
        // This still runs so a later flip of that flag maps it after boot.
        // F4 owns the overlay copy and starts off.
        revealHome(150)
    },
})
