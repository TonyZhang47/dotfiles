import GLib from "gi://GLib?version=2.0"
import Gio from "gi://Gio?version=2.0"
import { Astal, Gdk, Gtk } from "ags/gtk4"
import { With, createState } from "ags"
import app from "ags/gtk4/app"
import { HOME, script } from "../lib"

// The picker is a bottom filmstrip, so a style reload no longer moves a list.
export function wallpaperScrollY() {
    return 0
}

export function restoreWallpaperScroll(_y: number) {}

type Kind = "live" | "static"
type Item = { id: string; name: string; pretty: string; file: string; preview: string; kind: Kind }
type Tag = { id: string; name: string; items: Item[] }
type View = { tags: Tag[]; tag: number; index: number; current: string }

const STATIC_DIR = `${HOME}/.config/wallpapers`
const LIVE_DIR = `${HOME}/.config/live-wallpapers`
const STATIC_EXT = new Set(["jpg", "jpeg", "png", "webp"])
const LIVE_EXT = new Set(["gif", "webp"])

const SIZES = [
    { w: 288, h: 162 },
    { w: 236, h: 133 },
    { w: 200, h: 112 },
]
const SLOTS = [-2, -1, 0, 1, 2]
const STRIP_WIDTH = SLOTS.reduce((sum, delta, index) => {
    const size = SIZES[Math.min(SIZES.length - 1, Math.abs(delta))]
    return sum + size.w + (index === 0 ? 0 : 8)
}, 0)

function prettify(name: string) {
    const cleaned = name.replace(/[-_.]?\d{3,5}x\d{1,5}([-_.].*)?$/, "").replace(/[-_]+/g, " ").trim()
    return cleaned || name
}

function readCurrent() {
    try {
        const [ok, bytes] = GLib.file_get_contents(`${STATIC_DIR}/.current`)
        if (!ok || !bytes) return ""
        return new TextDecoder().decode(bytes).trim()
    } catch {
        return ""
    }
}

function imagesIn(dir: string, exts: Set<string>, kind: Kind): Item[] {
    const folder = Gio.File.new_for_path(dir)
    if (!folder.query_exists(null)) return []
    const items: Item[] = []
    let listing: Gio.FileEnumerator
    try {
        listing = folder.enumerate_children("standard::name,standard::type", Gio.FileQueryInfoFlags.NONE, null)
    } catch {
        return []
    }
    let info: Gio.FileInfo | null
    while ((info = listing.next_file(null))) {
        if (info.get_file_type() !== Gio.FileType.REGULAR) continue
        const base = info.get_name()
        if (!base || base.startsWith(".") || base.startsWith("preview-")) continue
        const dot = base.lastIndexOf(".")
        if (dot < 1) continue
        const ext = base.slice(dot + 1).toLowerCase()
        if (!exts.has(ext)) continue
        const stem = base.slice(0, dot)
        const file = `${dir}/${base}`
        const preview = `${dir}/preview-${stem}.jpg`
        items.push({
            id: kind === "live" ? `live:${stem}` : stem,
            name: stem,
            pretty: prettify(stem),
            file,
            preview: GLib.file_test(preview, GLib.FileTest.EXISTS) ? preview : file,
            kind,
        })
    }
    listing.close(null)
    items.sort((a, b) => a.name.localeCompare(b.name, undefined, { numeric: true, sensitivity: "base" }))
    return items
}

function subdirs(dir: string) {
    const folder = Gio.File.new_for_path(dir)
    if (!folder.query_exists(null)) return []
    const names: string[] = []
    let listing: Gio.FileEnumerator
    try {
        listing = folder.enumerate_children("standard::name,standard::type", Gio.FileQueryInfoFlags.NONE, null)
    } catch {
        return []
    }
    let info: Gio.FileInfo | null
    while ((info = listing.next_file(null))) {
        if (info.get_file_type() !== Gio.FileType.DIRECTORY) continue
        const name = info.get_name()
        if (name && !name.startsWith(".")) names.push(name)
    }
    listing.close(null)
    names.sort((a, b) => a.localeCompare(b, undefined, { sensitivity: "base" }))
    return names
}

function tagsFrom(root: string, exts: Set<string>, kind: Kind, looseName: string): Tag[] {
    const tags = subdirs(root)
        .map((name) => ({
            id: `${root}/${name}`,
            name: prettify(name),
            items: imagesIn(`${root}/${name}`, exts, kind),
        }))
        .filter((tag) => tag.items.length > 0)
    const loose = imagesIn(root, exts, kind)
    if (loose.length) tags.push({ id: root, name: looseName, items: loose })
    return tags
}

function loadTags() {
    return [...tagsFrom(STATIC_DIR, STATIC_EXT, "static", "Stills"), ...tagsFrom(LIVE_DIR, LIVE_EXT, "live", "Live")]
}

function focusCurrent(tags: Tag[], current: string) {
    for (let tag = 0; tag < tags.length; tag++) {
        const index = tags[tag].items.findIndex((item) => item.file === current)
        if (index >= 0) return { tag, index }
    }
    const tag = tags.findIndex((entry) => entry.items.length > 0)
    return { tag: tag < 0 ? 0 : tag, index: 0 }
}

function tagIds(tags: Tag[]) {
    return tags.map((tag) => tag.items.map((item) => item.file).join("|")).join("\n")
}

export function Wallpaper() {
    const mon = app.get_monitors()[0]
    const geo = mon?.get_geometry()
    const initialTags = loadTags()
    const initialCurrent = readCurrent()
    const initialFocus = focusCurrent(initialTags, initialCurrent)
    const [view, setView] = createState<View>({
        tags: initialTags,
        tag: initialFocus.tag,
        index: initialFocus.index,
        current: initialCurrent,
    })
    let win: Astal.Window | null = null

    const reload = (refocus: boolean) => {
        const tags = loadTags()
        const current = readCurrent()
        const prev = view.peek()
        if (!refocus && tagIds(tags) === tagIds(prev.tags)) {
            if (current !== prev.current) setView({ ...prev, current })
            return
        }
        const focus = refocus ? focusCurrent(tags, current) : { tag: prev.tag, index: prev.index }
        const items = tags[focus.tag]?.items ?? []
        setView({
            tags,
            current,
            tag: Math.min(focus.tag, Math.max(0, tags.length - 1)),
            index: items.length ? focus.index % items.length : 0,
        })
    }

    const step = (by: number) => {
        const current = view.peek()
        const items = current.tags[current.tag]?.items ?? []
        if (!items.length) return
        const n = items.length
        setView({ ...current, index: (current.index + by + n) % n })
    }

    const switchTag = (by: number) => {
        const current = view.peek()
        if (current.tags.length < 2) return
        const tag = (current.tag + by + current.tags.length) % current.tags.length
        const items = current.tags[tag].items
        const applied = items.findIndex((item) => item.file === current.current)
        setView({ ...current, tag, index: applied >= 0 ? applied : 0 })
    }

    const apply = (close: boolean) => {
        const current = view.peek()
        const item = current.tags[current.tag]?.items[current.index]
        if (!item) return
        setView({ ...current, current: item.file })
        script("change-wallpaper.sh", item.id)
        if (close && win) win.visible = false
    }

    const pickRandom = () => {
        const current = view.peek()
        const n = current.tags[current.tag]?.items.length ?? 0
        if (n < 2) return
        const offset = 1 + Math.floor(Math.random() * (n - 1))
        setView({ ...current, index: (current.index + offset) % n })
    }

    GLib.timeout_add(GLib.PRIORITY_DEFAULT, 10000, () => {
        reload(false)
        return GLib.SOURCE_CONTINUE
    })

    return (
        <window
            name="wallpaper"
            namespace="ags"
            application={app}
            visible={false}
            exclusivity={Astal.Exclusivity.IGNORE}
            layer={Astal.Layer.OVERLAY}
            keymode={Astal.Keymode.EXCLUSIVE}
            anchor={Astal.WindowAnchor.TOP | Astal.WindowAnchor.BOTTOM | Astal.WindowAnchor.LEFT | Astal.WindowAnchor.RIGHT}
            widthRequest={geo?.width ?? 1280}
            heightRequest={geo?.height ?? 800}
            $={(self) => {
                win = self
                const keys = new Gtk.EventControllerKey()
                keys.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
                keys.connect("key-pressed", (_ctrl, keyval) => {
                    if (keyval === Gdk.KEY_Escape) {
                        self.visible = false
                        return true
                    }
                    if (keyval === Gdk.KEY_Left) {
                        step(-1)
                        return true
                    }
                    if (keyval === Gdk.KEY_Right) {
                        step(1)
                        return true
                    }
                    if (keyval === Gdk.KEY_Up) {
                        switchTag(-1)
                        return true
                    }
                    if (keyval === Gdk.KEY_Down) {
                        switchTag(1)
                        return true
                    }
                    if (keyval === Gdk.KEY_Return || keyval === Gdk.KEY_KP_Enter) {
                        apply(true)
                        return true
                    }
                    if (keyval === Gdk.KEY_space) {
                        apply(false)
                        return true
                    }
                    if (keyval === Gdk.KEY_r || keyval === Gdk.KEY_R) {
                        pickRandom()
                        return true
                    }
                    return false
                })
                self.add_controller(keys)
                self.connect("notify::visible", () => {
                    if (self.visible) reload(true)
                })
            }}
        >
            <overlay>
                <button
                    cssClasses={["wp-dismiss"]}
                    vexpand
                    hexpand
                    focusable={false}
                    canFocus={false}
                    onClicked={() => {
                        if (win) win.visible = false
                    }}
                />
                <box
                    $type="overlay"
                    cssClasses={["wp-panel"]}
                    orientation={Gtk.Orientation.VERTICAL}
                    valign={Gtk.Align.END}
                    halign={Gtk.Align.FILL}
                    marginBottom={28}
                    marginStart={28}
                    marginEnd={28}
                    heightRequest={236}
                    $={(panel) => {
                        panel.overflow = Gtk.Overflow.HIDDEN
                        const scroll = new Gtk.EventControllerScroll({
                            flags: Gtk.EventControllerScrollFlags.VERTICAL,
                        })
                        scroll.connect("scroll", (_ctrl, _dx, dy) => {
                            step(dy > 0 ? 1 : -1)
                            return true
                        })
                        panel.add_controller(scroll)
                    }}
                >
                    <With value={view}>
                        {(current) => {
                            const tag = current.tags[current.tag]
                            const items = tag?.items ?? []
                            const n = items.length
                            const selected = n ? items[current.index % n] : null
                            return (
                                <box orientation={Gtk.Orientation.VERTICAL} spacing={12} vexpand>
                                    <box vexpand />
                                    <box spacing={18}>
                                        <box
                                            orientation={Gtk.Orientation.VERTICAL}
                                            valign={Gtk.Align.CENTER}
                                            widthRequest={148}
                                            spacing={2}
                                        >
                                            {current.tags.map((entry, tagIndex) => (
                                                <button
                                                    cssClasses={["wp-tag"]}
                                                    focusable={false}
                                                    canFocus={false}
                                                    onClicked={() => {
                                                        const applied = entry.items.findIndex((item) => item.file === view.peek().current)
                                                        setView({
                                                            ...view.peek(),
                                                            tag: tagIndex,
                                                            index: applied >= 0 ? applied : 0,
                                                        })
                                                    }}
                                                >
                                                    <box spacing={8}>
                                                        <box
                                                            cssClasses={
                                                                tagIndex === current.tag
                                                                    ? ["wp-tag-bar", "wp-tag-bar-on"]
                                                                    : ["wp-tag-bar"]
                                                            }
                                                            valign={Gtk.Align.CENTER}
                                                        />
                                                        <label
                                                            cssClasses={
                                                                tagIndex === current.tag
                                                                    ? ["wp-tag-name", "wp-tag-name-on"]
                                                                    : ["wp-tag-name"]
                                                            }
                                                            hexpand
                                                            halign={Gtk.Align.START}
                                                            label={entry.name}
                                                        />
                                                        <label
                                                            cssClasses={
                                                                tagIndex === current.tag
                                                                    ? ["wp-tag-count", "wp-tag-count-on"]
                                                                    : ["wp-tag-count"]
                                                            }
                                                            label={String(entry.items.length)}
                                                        />
                                                    </box>
                                                </button>
                                            ))}
                                        </box>
                                        <box
                                            widthRequest={STRIP_WIDTH}
                                            heightRequest={162}
                                            halign={Gtk.Align.CENTER}
                                            valign={Gtk.Align.CENTER}
                                            spacing={8}
                                        >
                                            {SLOTS.map((delta) => {
                                                const size = SIZES[Math.min(SIZES.length - 1, Math.abs(delta))]
                                                const item =
                                                    n > 1 || (n === 1 && delta === 0)
                                                        ? items[(current.index + delta + n * 8) % n]
                                                        : null
                                                if (!item) {
                                                    return <box widthRequest={size.w} heightRequest={size.h} />
                                                }
                                                const applied = item.file === current.current
                                                return (
                                                    <button
                                                        cssClasses={
                                                            delta === 0
                                                                ? ["wp-tile", "wp-tile-on"]
                                                                : ["wp-tile", Math.abs(delta) === 1 ? "wp-tile-near" : "wp-tile-far"]
                                                        }
                                                        focusable={false}
                                                        canFocus={false}
                                                        valign={Gtk.Align.CENTER}
                                                        halign={Gtk.Align.CENTER}
                                                        widthRequest={size.w}
                                                        heightRequest={size.h}
                                                        onClicked={() => {
                                                            if (delta === 0) apply(true)
                                                            else step(delta)
                                                        }}
                                                        $={(btn) => {
                                                            btn.overflow = Gtk.Overflow.HIDDEN
                                                            btn.valign = Gtk.Align.CENTER
                                                            btn.halign = Gtk.Align.CENTER
                                                            btn.set_size_request(size.w, size.h)
                                                            const overlay = new Gtk.Overlay()
                                                            overlay.set_size_request(size.w, size.h)
                                                            overlay.hexpand = false
                                                            overlay.vexpand = false
                                                            overlay.overflow = Gtk.Overflow.HIDDEN
                                                            const pic = new Gtk.Picture({
                                                                file: Gio.File.new_for_path(item.preview),
                                                                contentFit: Gtk.ContentFit.COVER,
                                                                canShrink: true,
                                                                hexpand: true,
                                                                vexpand: true,
                                                            })
                                                            pic.add_css_class("wp-pic")
                                                            overlay.set_child(pic)
                                                            if (applied) {
                                                                const mark = new Gtk.Label({
                                                                    label: "✓",
                                                                    halign: Gtk.Align.END,
                                                                    valign: Gtk.Align.START,
                                                                })
                                                                mark.add_css_class("wp-check")
                                                                overlay.add_overlay(mark)
                                                            }
                                                            btn.set_child(overlay)
                                                        }}
                                                    />
                                                )
                                            })}
                                        </box>
                                    </box>
                                    <box>
                                        <label hexpand />
                                        <label
                                            cssClasses={["wp-name"]}
                                            label={selected ? selected.pretty : current.tags.length ? "Nothing here" : "No wallpapers"}
                                        />
                                        <label
                                            cssClasses={["wp-count"]}
                                            hexpand
                                            halign={Gtk.Align.END}
                                            visible={n > 0}
                                            label={n > 0 ? `${(current.index % n) + 1} / ${n}` : ""}
                                        />
                                    </box>
                                </box>
                            )
                        }}
                    </With>
                </box>
            </overlay>
        </window>
    )
}
