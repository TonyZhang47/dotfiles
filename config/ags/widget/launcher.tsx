import GLib from "gi://GLib?version=2.0"
import { Astal, Gdk, Gtk } from "ags/gtk4"
import { createState, For } from "ags"
import { execAsync } from "ags/process"
import app from "ags/gtk4/app"
import { SCRIPTS, run } from "../lib"

type Row = {
    kind: string
    title: string
    subtitle: string
    icon: string
    action: "app" | "copy" | "browse" | "run"
    value: string
}

const SCRIPT = `${SCRIPTS}/launcher.py`

function glyph(kind: string) {
    if (kind === "answer") return "="
    if (kind === "web") return "?"
    if (kind === "run") return ">"
    return "󰣆"
}

export function Launcher() {
    const [query, setQuery] = createState("")
    const [rows, setRows] = createState<Row[]>([])
    const [sel, setSel] = createState(0)
    let ticket = 0
    let win: Gtk.Window | null = null
    let scroll: Gtk.ScrolledWindow | null = null

    const refresh = (text: string) => {
        const mine = ++ticket
        execAsync(["python3", SCRIPT, "query", text])
            .then((out) => {
                if (mine !== ticket) return
                const parsed = JSON.parse(out) as { rows?: Row[] }
                setRows(Array.isArray(parsed.rows) ? parsed.rows : [])
                setSel(0)
                GLib.idle_add(GLib.PRIORITY_DEFAULT_IDLE, () => {
                    scrollTo(0)
                    return GLib.SOURCE_REMOVE
                })
            })
            .catch((err) => printerr(`launcher: ${err}`))
    }

    const scrollTo = (index: number) => {
        const adj = scroll?.get_vadjustment()
        if (!adj) return
        const rowH = 56
        const y = index * rowH
        const top = adj.get_value()
        const page = adj.get_page_size()
        if (y < top) adj.set_value(y)
        else if (y + rowH > top + page) adj.set_value(Math.max(0, y + rowH - page))
    }

    const move = (delta: number) => {
        const count = rows.peek().length
        if (!count) return
        const next = Math.max(0, Math.min(count - 1, sel.peek() + delta))
        setSel(next)
        scrollTo(next)
    }

    const activate = (row: Row | undefined, terminal = false) => {
        if (!row || !row.value) return
        if (win) win.visible = false
        if (row.action === "app") run(["python3", SCRIPT, "open", row.value])
        else if (row.action === "copy") run(["python3", SCRIPT, "copy", row.value])
        else if (row.action === "browse") run(["python3", SCRIPT, "browse", row.value])
        else if (row.action === "run") {
            const args = ["python3", SCRIPT, "run", row.value]
            if (terminal) args.push("--terminal")
            run(args)
        }
    }

    const onKey = (keyval: number, state: number) => {
        const ctrl = (state & Gdk.ModifierType.CONTROL_MASK) !== 0
        if (keyval === Gdk.KEY_Escape) {
            if (win) win.visible = false
            return true
        }
        if (keyval === Gdk.KEY_Up) {
            move(-1)
            return true
        }
        if (keyval === Gdk.KEY_Down || keyval === Gdk.KEY_Tab) {
            move(1)
            return true
        }
        if (keyval === Gdk.KEY_Return || keyval === Gdk.KEY_KP_Enter) {
            activate(rows.peek()[sel.peek()], ctrl)
            return true
        }
        if (keyval === Gdk.KEY_BackSpace) {
            const next = ctrl ? "" : [...query.peek()].slice(0, -1).join("")
            setQuery(next)
            refresh(next)
            return true
        }
        if (ctrl && keyval === Gdk.KEY_v) {
            execAsync(["wl-paste", "-n"])
                .then((text) => {
                    const next = query.peek() + text.replace(/\s+/g, " ").trim()
                    setQuery(next)
                    refresh(next)
                })
                .catch(() => {})
            return true
        }
        if (ctrl || (state & Gdk.ModifierType.ALT_MASK) !== 0) return false
        const code = Gdk.keyval_to_unicode(keyval)
        if (!code) return false
        const next = query.peek() + String.fromCodePoint(code)
        setQuery(next)
        refresh(next)
        return true
    }

    const mon = app.get_monitors()[0]
    const geo = mon?.get_geometry()
    const width = 560
    const height = 520
    const marginLeft = Math.max(12, Math.round(((geo?.width ?? 1280) - width) / 2))
    const marginTop = Math.max(24, Math.round(((geo?.height ?? 800) - height) / 2.4))

    return (
        <window
            name="launcher"
            namespace="ags"
            application={app}
            visible={false}
            exclusivity={Astal.Exclusivity.IGNORE}
            layer={Astal.Layer.OVERLAY}
            keymode={Astal.Keymode.EXCLUSIVE}
            anchor={Astal.WindowAnchor.TOP | Astal.WindowAnchor.LEFT}
            marginTop={marginTop}
            marginLeft={marginLeft}
            widthRequest={width}
            heightRequest={height}
            $={(self) => {
                win = self
                const keys = new Gtk.EventControllerKey()
                keys.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
                keys.connect("key-pressed", (_ctrl, keyval, _code, state) => onKey(keyval, state))
                self.add_controller(keys)
                self.connect("notify::visible", () => {
                    if (!self.visible) return
                    setQuery("")
                    setSel(0)
                    refresh("")
                })
            }}
        >
            <box cssClasses={["launch"]} orientation={Gtk.Orientation.VERTICAL} spacing={8}>
                <box cssClasses={["launch-search"]} spacing={10}>
                    <label cssClasses={["launch-glyph"]} label="󰍉" />
                    <label
                        cssClasses={query((q) => (q ? ["launch-query"] : ["launch-query", "launch-placeholder"]))}
                        hexpand
                        halign={Gtk.Align.START}
                        ellipsize={3}
                        label={query((q) => q || "Search apps")}
                    />
                    <label cssClasses={["launch-caret"]} label="|" />
                    <label cssClasses={["launch-modes"]} label="=   >   ?" />
                </box>
                <scrolledwindow
                    hexpand
                    vexpand
                    $={(sw) => {
                        scroll = sw
                    }}
                >
                    <box orientation={Gtk.Orientation.VERTICAL} spacing={4}>
                        <label
                            cssClasses={["launch-empty"]}
                            halign={Gtk.Align.START}
                            visible={rows((list) => list.length === 0)}
                            label="No matches"
                        />
                        <box orientation={Gtk.Orientation.VERTICAL} spacing={4}>
                            <For each={rows} id={(item) => `${item.action}:${item.value}:${item.title}`}>
                                {(item, index) => (
                                    <button
                                        cssClasses={sel((selected) =>
                                            selected === index()
                                                ? ["launch-row", "launch-row-on"]
                                                : ["launch-row"],
                                        )}
                                        onClicked={() => activate(item)}
                                        $={(btn) => {
                                            const motion = new Gtk.EventControllerMotion()
                                            motion.connect("enter", () => setSel(index.peek()))
                                            btn.add_controller(motion)
                                        }}
                                    >
                                        <box spacing={12}>
                                            {item.kind === "app" && item.icon ? (
                                                <image cssClasses={["launch-icon"]} iconName={item.icon} pixelSize={28} />
                                            ) : (
                                                <label cssClasses={["launch-row-glyph"]} label={glyph(item.kind)} />
                                            )}
                                            <box orientation={Gtk.Orientation.VERTICAL} hexpand>
                                                <label
                                                    cssClasses={["launch-title"]}
                                                    halign={Gtk.Align.START}
                                                    ellipsize={3}
                                                    label={item.title}
                                                />
                                                {item.subtitle ? (
                                                    <label
                                                        cssClasses={["launch-sub"]}
                                                        halign={Gtk.Align.START}
                                                        ellipsize={3}
                                                        label={item.subtitle}
                                                    />
                                                ) : null}
                                            </box>
                                        </box>
                                    </button>
                                )}
                            </For>
                        </box>
                    </box>
                </scrolledwindow>
            </box>
        </window>
    )
}
