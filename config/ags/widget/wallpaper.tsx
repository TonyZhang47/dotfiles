import Cairo from "cairo"
import GLib from "gi://GLib?version=2.0"
import Gio from "gi://Gio?version=2.0"
import GdkPixbuf from "gi://GdkPixbuf?version=2.0"
import { Astal, Gdk, Gtk } from "ags/gtk4"
import { With, createState } from "ags"
import { readFile } from "ags/file"
import app from "ags/gtk4/app"
import { CONFIG, HOME, script } from "../lib"

// centered rhombus carousel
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
    { w: 304, h: 212 },
    { w: 188, h: 132 },
    { w: 124, h: 88 },
]
const SLOTS = [-2, -1, 0, 1, 2]
const STRIP_GAP = 14
const STRIP_PAD = 28
const STRIP_WIDTH =
    SLOTS.reduce((sum, delta, index) => {
        const size = SIZES[Math.min(SIZES.length - 1, Math.abs(delta))]
        return sum + size.w + (index === 0 ? 0 : STRIP_GAP)
    }, 0) +
    STRIP_PAD * 2
const STRIP_HEIGHT = SIZES[0].h + 8

function slotLayout() {
    const placed: Array<{ delta: number; x: number; y: number; w: number; h: number }> = []
    let x = STRIP_PAD
    for (const delta of SLOTS) {
        const size = SIZES[Math.min(SIZES.length - 1, Math.abs(delta))]
        placed.push({
            delta,
            x,
            y: Math.round((STRIP_HEIGHT - size.h) / 2),
            w: size.w,
            h: size.h,
        })
        x += size.w + STRIP_GAP
    }
    return placed
}

function hex(color: string) {
    const n = Number.parseInt(color.slice(1), 16)
    return [(n >> 16) / 255, ((n >> 8) & 255) / 255, (n & 255) / 255]
}

function paintColors() {
    const fallback = { ink: "#beb4a4", accent: "#baaa90", dim: "#1d2021" }
    try {
        const bytes = readFile(`${CONFIG}/colors.scss`)
        const pick = (name: string, or: string) => {
            const found = bytes.match(new RegExp(`\\$${name}:\\s*(#[0-9a-fA-F]{6})`))
            return found ? found[1] : or
        }
        return {
            ink: pick("color7", fallback.ink),
            accent: pick("color6", fallback.accent),
            dim: pick("color0", fallback.dim),
        }
    } catch {
        return fallback
    }
}

function rhombusPath(cr: Cairo.Context, w: number, h: number, inset: number) {
    cr.moveTo(w / 2, inset)
    cr.lineTo(w - inset, h / 2)
    cr.lineTo(w / 2, h - inset)
    cr.lineTo(inset, h / 2)
    cr.closePath()
}

function paintPreview(cr: Cairo.Context, path: string, w: number, h: number) {
    let pix: GdkPixbuf.Pixbuf | null = null
    try {
        pix = GdkPixbuf.Pixbuf.new_from_file(path)
    } catch {
        pix = null
    }
    if (!pix) return
    const pw = pix.get_width()
    const ph = pix.get_height()
    if (pw < 1 || ph < 1) return
    const scale = Math.max(w / pw, h / ph)
    const dw = pw * scale
    const dh = ph * scale
    cr.save()
    cr.translate((w - dw) / 2, (h - dh) / 2)
    cr.scale(scale, scale)
    Gdk.cairo_set_source_pixbuf(cr, pix, 0, 0)
    cr.paint()
    cr.restore()
}

function drawRhombus(
    cr: Cairo.Context,
    w: number,
    h: number,
    path: string,
    selected: boolean,
    applied: boolean,
    fade: number,
) {
    const paint = paintColors()
    const accent = hex(paint.accent)
    const ink = hex(paint.ink)
    const dim = hex(paint.dim)
    const inset = selected ? 5 : 3

    cr.save()
    rhombusPath(cr, w, h, inset)
    cr.clip()
    paintPreview(cr, path, w, h)
    if (fade > 0) {
        cr.setSourceRGBA(dim[0], dim[1], dim[2], fade)
        cr.paint()
    }
    cr.restore()

    rhombusPath(cr, w, h, inset)
    cr.setLineJoin(Cairo.LineJoin.ROUND)
    cr.setLineWidth(selected ? 3.2 : 1.6)
    if (selected) cr.setSourceRGBA(accent[0], accent[1], accent[2], 0.96)
    else cr.setSourceRGBA(ink[0], ink[1], ink[2], 0.42)
    cr.stroke()

    if (applied) {
        const cx = w / 2
        const cy = inset + (selected ? 16 : 11)
        const r = selected ? 8 : 5.5
        cr.moveTo(cx, cy - r)
        cr.lineTo(cx + r, cy)
        cr.lineTo(cx, cy + r)
        cr.lineTo(cx - r, cy)
        cr.closePath()
        cr.setSourceRGBA(accent[0], accent[1], accent[2], 0.95)
        cr.fill()
    }
}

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
                self.overflow = Gtk.Overflow.VISIBLE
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
                    valign={Gtk.Align.CENTER}
                    halign={Gtk.Align.CENTER}
                    spacing={16}
                    $={(panel) => {
                        panel.overflow = Gtk.Overflow.VISIBLE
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
                                <box orientation={Gtk.Orientation.VERTICAL} spacing={16} halign={Gtk.Align.CENTER}>
                                    <box spacing={8} halign={Gtk.Align.CENTER}>
                                        {current.tags.map((entry, tagIndex) => (
                                            <button
                                                cssClasses={
                                                    tagIndex === current.tag ? ["wp-tag", "wp-tag-on"] : ["wp-tag"]
                                                }
                                                focusable={false}
                                                canFocus={false}
                                                onClicked={() => {
                                                    const applied = entry.items.findIndex(
                                                        (item) => item.file === view.peek().current,
                                                    )
                                                    setView({
                                                        ...view.peek(),
                                                        tag: tagIndex,
                                                        index: applied >= 0 ? applied : 0,
                                                    })
                                                }}
                                            >
                                                <box spacing={8}>
                                                    <label
                                                        cssClasses={
                                                            tagIndex === current.tag
                                                                ? ["wp-tag-name", "wp-tag-name-on"]
                                                                : ["wp-tag-name"]
                                                        }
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
                                    <overlay
                                        widthRequest={STRIP_WIDTH}
                                        heightRequest={STRIP_HEIGHT}
                                        halign={Gtk.Align.CENTER}
                                        $={(strip) => {
                                            strip.overflow = Gtk.Overflow.VISIBLE
                                            strip.set_size_request(STRIP_WIDTH, STRIP_HEIGHT)
                                        }}
                                    >
                                        <box widthRequest={STRIP_WIDTH} heightRequest={STRIP_HEIGHT} />
                                        {slotLayout().map((slot) => {
                                            const item =
                                                n > 1 || (n === 1 && slot.delta === 0)
                                                    ? items[(current.index + slot.delta + n * 8) % n]
                                                    : null
                                            if (!item) return <box />
                                            const applied = item.file === current.current
                                            const fade = slot.delta === 0 ? 0 : Math.abs(slot.delta) === 1 ? 0.22 : 0.42
                                            return (
                                                <box
                                                    $type="overlay"
                                                    cssClasses={
                                                        slot.delta === 0
                                                            ? ["wp-tile", "wp-tile-on"]
                                                            : [
                                                                  "wp-tile",
                                                                  Math.abs(slot.delta) === 1 ? "wp-tile-near" : "wp-tile-far",
                                                              ]
                                                    }
                                                    halign={Gtk.Align.START}
                                                    valign={Gtk.Align.START}
                                                    marginStart={slot.x}
                                                    marginTop={slot.y}
                                                    widthRequest={slot.w}
                                                    heightRequest={slot.h}
                                                    $={(tile) => {
                                                        tile.overflow = Gtk.Overflow.VISIBLE
                                                        tile.set_size_request(slot.w, slot.h)
                                                        const area = new Gtk.DrawingArea()
                                                        area.set_content_width(slot.w)
                                                        area.set_content_height(slot.h)
                                                        area.set_size_request(slot.w, slot.h)
                                                        area.set_draw_func((_area, cr, w, h) => {
                                                            drawRhombus(
                                                                cr,
                                                                w,
                                                                h,
                                                                item.preview,
                                                                slot.delta === 0,
                                                                applied,
                                                                fade,
                                                            )
                                                        })
                                                        const click = new Gtk.GestureClick()
                                                        click.connect("released", () => {
                                                            if (slot.delta === 0) apply(true)
                                                            else step(slot.delta)
                                                        })
                                                        area.add_controller(click)
                                                        tile.append(area)
                                                    }}
                                                />
                                            )
                                        })}
                                    </overlay>
                                    <box spacing={16} halign={Gtk.Align.CENTER}>
                                        <label
                                            cssClasses={["wp-name"]}
                                            label={selected ? selected.pretty : current.tags.length ? "Nothing here" : "No wallpapers"}
                                        />
                                        <label
                                            cssClasses={["wp-count"]}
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
