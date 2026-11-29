import GLib from "gi://GLib?version=2.0"
import Gio from "gi://Gio?version=2.0"
import { Astal, Gdk, Gtk } from "ags/gtk4"
import { With } from "ags"
import { createPoll } from "ags/time"
import { execAsync } from "ags/process"
import app from "ags/gtk4/app"
import { HOME, script } from "../lib"

let vadj: Gtk.Adjustment | null = null

export function wallpaperScrollY() {
    return vadj?.get_value() ?? 0
}

// Theme reload and list rebuilds both drop the adjustment to 0. Put it back
// once the tiles have a height again, and keep it there through the style pass.
export function restoreWallpaperScroll(y: number) {
    if (y <= 1) return
    const started = GLib.get_monotonic_time()
    let stable = 0
    GLib.timeout_add(GLib.PRIORITY_DEFAULT, 16, () => {
        if (!vadj) return GLib.SOURCE_REMOVE
        const max = Math.max(0, vadj.get_upper() - vadj.get_page_size())
        if (max + 1 < y) {
            stable = 0
            if (GLib.get_monotonic_time() - started > 600000) return GLib.SOURCE_REMOVE
            return GLib.SOURCE_CONTINUE
        }
        const target = Math.min(y, max)
        if (Math.abs(vadj.get_value() - target) > 1) {
            vadj.set_value(target)
            stable = 0
        } else {
            stable += 1
        }
        if (stable >= 4) return GLib.SOURCE_REMOVE
        if (GLib.get_monotonic_time() - started > 500000) return GLib.SOURCE_REMOVE
        return GLib.SOURCE_CONTINUE
    })
}

function sameNames(a: string[], b: string[]) {
    return a.length === b.length && a.every((name, i) => name === b[i])
}

function namesPoll(cmd: string) {
    return createPoll<string[]>([], 10000, async (prev) => {
        try {
            const out = await execAsync(["bash", "-c", cmd])
            const next = JSON.parse(out) as string[]
            if (!Array.isArray(next) || sameNames(next, prev)) return prev
            const y = wallpaperScrollY()
            GLib.idle_add(GLib.PRIORITY_DEFAULT_IDLE, () => {
                restoreWallpaperScroll(y)
                return GLib.SOURCE_REMOVE
            })
            return next
        } catch {
            return prev
        }
    })
}

const live = namesPoll(`"${HOME}/.config/ags/scripts/get-live-wallpapers.sh"`)
const stills = namesPoll(`"${HOME}/.config/ags/scripts/get-wallpapers.sh"`)

function previewPath(kind: "live" | "static", name: string) {
    const dir = kind === "live" ? `${HOME}/.config/live-wallpapers` : `${HOME}/.config/wallpapers`
    return `${dir}/preview-${name}.jpg`
}

function Tile({ name, kind }: { name: string; kind: "live" | "static" }) {
    const preview = previewPath(kind, name)
    const exists = GLib.file_test(preview, GLib.FileTest.EXISTS)
    return (
        <button
            cssClasses={["image-container"]}
            focusable={false}
            canFocus={false}
            focusOnClick={false}
            onClicked={() =>
                script("change-wallpaper.sh", kind === "live" ? `live:${name}` : name)
            }
        >
            {exists ? (
                <Gtk.Picture
                    file={Gio.File.new_for_path(preview)}
                    contentFit={Gtk.ContentFit.COVER}
                    widthRequest={286}
                    heightRequest={180}
                    cssClasses={["image-list-preview"]}
                />
            ) : (
                <label label={name} />
            )}
        </button>
    )
}

export function Wallpaper() {
    const mon = app.get_monitors()[0]
    const height = Math.round((mon?.get_geometry().height ?? 1200) * 0.9)

    return (
        <window
            name="wallpaper"
            namespace="ags"
            application={app}
            visible={false}
            exclusivity={Astal.Exclusivity.IGNORE}
            layer={Astal.Layer.OVERLAY}
            keymode={Astal.Keymode.EXCLUSIVE}
            anchor={Astal.WindowAnchor.LEFT}
            $={(self) => {
                const keys = new Gtk.EventControllerKey()
                keys.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
                keys.connect("key-pressed", (_ctrl, keyval) => {
                    if (keyval !== Gdk.KEY_Escape) return false
                    self.visible = false
                    return true
                })
                self.add_controller(keys)
            }}
            marginLeft={64}
            widthRequest={310}
            heightRequest={height}
        >
            <box cssClasses={["window"]} orientation={Gtk.Orientation.VERTICAL}>
                <scrolledwindow
                    hexpand
                    vexpand
                    focusable={false}
                    $={(sw) => {
                        vadj = sw.get_vadjustment()
                        const content = sw.get_child()
                        const vp =
                            content instanceof Gtk.Viewport ? content : content?.get_parent()
                        if (vp instanceof Gtk.Viewport) vp.scroll_to_focus = false
                    }}
                >
                    <box orientation={Gtk.Orientation.VERTICAL}>
                        <box cssClasses={["wp-section-head"]} hexpand>
                            <label
                                cssClasses={["wp-section-title"]}
                                halign={Gtk.Align.START}
                                label="Live"
                            />
                        </box>
                        <With value={live}>
                            {(names) => (
                                <box orientation={Gtk.Orientation.VERTICAL}>
                                    {names.map((name) => (
                                        <Tile name={name} kind="live" />
                                    ))}
                                </box>
                            )}
                        </With>
                        <box cssClasses={["wp-section-head"]} hexpand>
                            <label
                                cssClasses={["wp-section-title"]}
                                halign={Gtk.Align.START}
                                label="Static"
                            />
                        </box>
                        <With value={stills}>
                            {(names) => (
                                <box orientation={Gtk.Orientation.VERTICAL}>
                                    {names.map((name) => (
                                        <Tile name={name} kind="static" />
                                    ))}
                                </box>
                            )}
                        </With>
                    </box>
                </scrolledwindow>
            </box>
        </window>
    )
}
