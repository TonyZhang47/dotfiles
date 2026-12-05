import GLib from "gi://GLib?version=2.0"
import { Astal, Gdk, Gtk } from "ags/gtk4"
import { createState, With } from "ags"
import { monitorFile, readFile } from "ags/file"
import { execAsync } from "ags/process"
import app from "ags/gtk4/app"
import { CONFIG, SCRIPTS } from "../lib"

type Server = {
    name: string
    active: boolean
    code: string
    country: string
    lat: number
    lon: number
}

type Conf = Server & { path: string; folder: string }
type Feed = { connections: Server[]; files: Conf[] }
type Kind = "servers" | "import"

const EMPTY: Feed = { connections: [], files: [] }
const CITIES: Array<[number, number]> = [
    [40.7, -74], [34, -118], [41.9, -87.6], [49.2, -123], [19.4, -99.1],
    [51.5, -0.1], [48.9, 2.3], [52.5, 13.4], [52.4, 4.9], [41.9, 12.5],
    [59.3, 18.1], [55.7, 12.6], [35.7, 139.7], [37.6, 127], [1.3, 103.8],
    [22.3, 114.2], [-33.9, 151.2], [-37.8, 145], [-23.5, -46.6], [-26.2, 28],
    [25.2, 55.3], [19.1, 72.9], [31.2, 121.5], [13.8, 100.5], [30, 31.2],
    [64.1, -21.9], [59.9, 10.8], [50.1, 14.4], [47.4, 19.1], [37.9, 23.7],
]

const aim = { lat: 28, lon: -20, on: false }
let canvas: Gtk.DrawingArea | null = null

function hex(color: string) {
    const n = Number.parseInt(color.slice(1), 16)
    return [(n >> 16) / 255, ((n >> 8) & 255) / 255, (n & 255) / 255]
}

function colors() {
    const fallback = { ink: "#ccbdb4", accent: "#cbb1a2", line: "#44445d", fill: "#38384d" }
    try {
        const bytes = readFile(`${CONFIG}/colors.scss`)
        const pick = (name: string, or: string) => {
            const found = bytes.match(new RegExp(`\\$${name}:\\s*(#[0-9a-fA-F]{6})`))
            return found ? found[1] : or
        }
        return {
            ink: pick("color7", fallback.ink),
            accent: pick("color6", fallback.accent),
            line: pick("color2", fallback.line),
            fill: pick("color1", fallback.fill),
        }
    } catch {
        return fallback
    }
}

function project(lat: number, lon: number, lat0: number, lon0: number) {
    const φ = (lat * Math.PI) / 180
    const λ = (lon * Math.PI) / 180
    const φ0 = (lat0 * Math.PI) / 180
    const λ0 = (lon0 * Math.PI) / 180
    const front = Math.sin(φ0) * Math.sin(φ) + Math.cos(φ0) * Math.cos(φ) * Math.cos(λ - λ0)
    if (front < 0.05) return null
    return {
        x: Math.cos(φ) * Math.sin(λ - λ0),
        y: Math.cos(φ0) * Math.sin(φ) - Math.sin(φ0) * Math.cos(φ) * Math.cos(λ - λ0),
    }
}

function drawGlobe(cr: any, width: number, height: number) {
    const paint = colors()
    const ink = hex(paint.ink)
    const accent = hex(paint.accent)
    const line = hex(paint.line)
    const fill = hex(paint.fill)
    const cx = width / 2
    const cy = height / 2 + 6
    const radius = Math.min(width, height) * 0.38
    cr.setSourceRGB(fill[0], fill[1], fill[2])
    cr.arc(cx, cy, radius, 0, Math.PI * 2)
    cr.fill()
    cr.setSourceRGB(line[0], line[1], line[2])
    cr.setLineWidth(1.5)
    cr.arc(cx, cy, radius, 0, Math.PI * 2)
    cr.stroke()
    cr.setLineWidth(1)
    const ring = (pts: Array<{ x: number; y: number } | null>) => {
        let started = false
        for (const pt of pts) {
            if (!pt) {
                started = false
                continue
            }
            const x = cx + pt.x * radius
            const y = cy - pt.y * radius
            if (!started) {
                cr.moveTo(x, y)
                started = true
            } else cr.lineTo(x, y)
        }
        cr.stroke()
    }
    for (const lat of [-60, -30, 0, 30, 60]) {
        const pts = []
        for (let lon = -180; lon <= 180; lon += 6) pts.push(project(lat, lon, aim.lat, aim.lon))
        ring(pts)
    }
    for (const lon of [-120, -60, 0, 60, 120]) {
        const pts = []
        for (let lat = -80; lat <= 80; lat += 4) pts.push(project(lat, lon, aim.lat, aim.lon))
        ring(pts)
    }
    cr.setSourceRGB(ink[0], ink[1], ink[2])
    for (const [lat, lon] of CITIES) {
        const pt = project(lat, lon, aim.lat, aim.lon)
        if (!pt) continue
        cr.arc(cx + pt.x * radius, cy - pt.y * radius, 2.2, 0, Math.PI * 2)
        cr.fill()
    }
    const here = project(aim.lat, aim.lon, aim.lat, aim.lon)
    if (!here) return
    const x = cx + here.x * radius
    const y = cy - here.y * radius
    cr.setSourceRGB(accent[0], accent[1], accent[2])
    cr.setLineWidth(2)
    cr.arc(x, y, aim.on ? 9 : 6, 0, Math.PI * 2)
    cr.stroke()
    cr.arc(x, y, 3, 0, Math.PI * 2)
    cr.fill()
}

function point(item: { lat: number; lon: number; active?: boolean } | undefined) {
    if (!item) return
    aim.lat = item.lat || 28
    aim.lon = item.lon || -20
    aim.on = Boolean(item.active)
    canvas?.queue_draw()
}

function rowsOf(data: Feed, kind: Kind, text: string) {
    const q = text.trim().toLowerCase()
    const source = kind === "import" ? data.files : data.connections
    return source.filter((item) => !q || `${item.name} ${item.country} ${item.code}`.toLowerCase().includes(q))
}

type View = { feed: Feed; query: string; sel: number; mode: Kind; status: string }

const START: View = { feed: EMPTY, query: "", sel: 0, mode: "servers", status: "" }

export function Vpn() {
    const [view, setView] = createState(START)
    const patch = (next: Partial<View>) => setView({ ...view.peek(), ...next })
    const setFeed = (feed: Feed) => patch({ feed })
    const setQuery = (query: string) => patch({ query })
    const setSel = (sel: number) => patch({ sel })
    const setMode = (mode: Kind) => patch({ mode })
    const setStatus = (status: string) => patch({ status })
    let win: Gtk.Window | null = null
    let poll = 0

    const refresh = () => {
        execAsync(["python3", `${SCRIPTS}/vpn.py`, "list"])
            .then((out) => setFeed(JSON.parse(out) as Feed))
            .catch(() => {})
    }

    const act = (item: Server | Conf | undefined) => {
        if (!item) return
        if ("path" in item) {
            setStatus("Importing…")
            execAsync(["python3", `${SCRIPTS}/vpn.py`, "import", item.path])
                .then((out) => {
                    const result = JSON.parse(out) as { ok?: boolean; error?: string }
                    setStatus(result.ok ? "Connected" : result.error || "Could not import")
                    setMode("servers")
                    setQuery("")
                    refresh()
                })
                .catch(() => setStatus("Could not import"))
            return
        }
        const down = item.active
        setStatus(down ? "Disconnecting…" : "Connecting…")
        execAsync(["python3", `${SCRIPTS}/vpn.py`, down ? "down" : "up", item.name])
            .then((out) => {
                const result = JSON.parse(out) as { ok?: boolean; error?: string }
                setStatus(result.ok ? (down ? "Disconnected" : "Connected") : result.error || "Could not connect")
                refresh()
            })
            .catch(() => setStatus("Could not connect"))
    }

    const onKey = (keyval: number) => {
        const now = view.peek()
        const list = rowsOf(now.feed, now.mode, now.query)
        if (keyval === Gdk.KEY_Escape) {
            if (now.query) {
                setQuery("")
                setSel(0)
                return true
            }
            if (now.mode === "import") {
                setMode("servers")
                setSel(0)
                return true
            }
            if (win) win.visible = false
            return true
        }
        if (keyval === Gdk.KEY_Up || keyval === Gdk.KEY_Down) {
            if (!list.length) return true
            const step = keyval === Gdk.KEY_Up ? -1 : 1
            const next = (now.sel + step + list.length) % list.length
            setSel(next)
            point(list[next])
            return true
        }
        if (keyval === Gdk.KEY_Return || keyval === Gdk.KEY_KP_Enter) {
            act(list[now.sel])
            return true
        }
        if (keyval === Gdk.KEY_BackSpace) {
            setQuery([...now.query].slice(0, -1).join(""))
            setSel(0)
            return true
        }
        const code = Gdk.keyval_to_unicode(keyval)
        if (code < 32 || code > 126) return false
        setQuery(now.query + String.fromCodePoint(code))
        setSel(0)
        return true
    }

    const mon = app.get_monitors()[0]
    const geo = mon?.get_geometry()
    const width = 900
    const height = 560
    const marginLeft = Math.max(12, Math.round(((geo?.width ?? 1280) - width) / 2))
    const marginTop = Math.max(24, Math.round(((geo?.height ?? 800) - height) / 2.4))

    return (
        <window
            name="vpn"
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
                keys.connect("key-pressed", (_ctrl, keyval) => onKey(keyval))
                self.add_controller(keys)
                monitorFile(`${CONFIG}/colors.scss`, () => canvas?.queue_draw())
                self.connect("notify::visible", () => {
                    if (poll) GLib.source_remove(poll)
                    poll = 0
                    canvas?.queue_draw()
                    if (!self.visible) return
                    setQuery("")
                    setSel(0)
                    setMode("servers")
                    setStatus("")
                    refresh()
                    poll = GLib.timeout_add(GLib.PRIORITY_DEFAULT, 2000, () => {
                        if (!self.visible) return GLib.SOURCE_REMOVE
                        refresh()
                        return GLib.SOURCE_CONTINUE
                    })
                })
            }}
        >
            <box cssClasses={["vpn-card"]} spacing={8}>
                <box
                    cssClasses={["vpn-globe"]}
                    widthRequest={340}
                    $={(box) => {
                        const area = new Gtk.DrawingArea()
                        area.set_hexpand(true)
                        area.set_vexpand(true)
                        area.set_draw_func((_area, cr, w, h) => drawGlobe(cr, w, h))
                        box.append(area)
                        canvas = area
                    }}
                />
                <box cssClasses={["vpn-side"]} orientation={Gtk.Orientation.VERTICAL} spacing={10} hexpand>
                    <With value={view}>
                                                        {(state) => {
                                                            const data = state.feed
                                                            const text = state.query
                                                            const kind = state.mode
                                                            const index = state.sel
                                                            const note = state.status
                                                            const list = rowsOf(data, kind, text)
                                                            const current = list[Math.min(index, Math.max(list.length - 1, 0))]
                                                            point(current ?? data.connections.find((item) => item.active))
                                                            const live = data.connections.find((item) => item.active)
                                                            const subtitle =
                                                                note ||
                                                                (kind === "import"
                                                                    ? "Choose a config"
                                                                    : live
                                                                      ? `Connected · ${live.country || live.name}`
                                                                      : data.connections.length
                                                                        ? `${data.connections.length} servers`
                                                                        : "No servers yet")
                                                            return (
                                                                <box orientation={Gtk.Orientation.VERTICAL} spacing={10} vexpand>
                                                                    <box spacing={8}>
                                                                        <box orientation={Gtk.Orientation.VERTICAL} hexpand>
                                                                            <label cssClasses={["vpn-title"]} halign={Gtk.Align.START} label="VPN" />
                                                                            <label cssClasses={["vpn-sub"]} halign={Gtk.Align.START} ellipsize={3} label={subtitle} />
                                                                        </box>
                                                                        <button
                                                                            cssClasses={["set-chip"]}
                                                                            onClicked={() => {
                                                                                setMode(kind === "import" ? "servers" : "import")
                                                                                setQuery("")
                                                                                setSel(0)
                                                                            }}
                                                                        >
                                                                            <label label={kind === "import" ? "Back" : "Import"} />
                                                                        </button>
                                                                    </box>
                                                                    <label
                                                                        cssClasses={["vpn-search"]}
                                                                        halign={Gtk.Align.START}
                                                                        label={text || "Search countries"}
                                                                    />
                                                                    <scrolledwindow vexpand hscrollbarPolicy={Gtk.PolicyType.NEVER}>
                                                                        <box orientation={Gtk.Orientation.VERTICAL} spacing={4}>
                                                                            {list.length === 0 ? (
                                                                                <label
                                                                                    cssClasses={["vpn-sub"]}
                                                                                    halign={Gtk.Align.START}
                                                                                    wrap
                                                                                    label={
                                                                                        kind === "import"
                                                                                            ? "No WireGuard file in Downloads, Documents, or Desktop."
                                                                                            : "Import a .conf to add a server."
                                                                                    }
                                                                                />
                                                                            ) : (
                                                                                list.map((item, row) => (
                                                                                    <button
                                                                                        cssClasses={row === index ? ["vpn-row", "vpn-row-on"] : ["vpn-row"]}
                                                                                        onClicked={() => {
                                                                                            setSel(row)
                                                                                            point(item)
                                                                                            act(item)
                                                                                        }}
                                                                                    >
                                                                                        <box spacing={10}>
                                                                                            <label cssClasses={["vpn-code"]} label={item.code || "•"} />
                                                                                            <box orientation={Gtk.Orientation.VERTICAL} hexpand>
                                                                                                <label
                                                                                                    cssClasses={["vpn-name"]}
                                                                                                    halign={Gtk.Align.START}
                                                                                                    ellipsize={3}
                                                                                                    label={item.country || item.name}
                                                                                                />
                                                                                                <label
                                                                                                    cssClasses={["vpn-meta"]}
                                                                                                    halign={Gtk.Align.START}
                                                                                                    ellipsize={3}
                                                                                                    label={
                                                                                                        "folder" in item
                                                                                                            ? `${item.name} · ${item.folder}`
                                                                                                            : item.country
                                                                                                              ? item.name
                                                                                                              : "No country in the name"
                                                                                                    }
                                                                                                />
                                                                                            </box>
                                                                                            {"active" in item && item.active ? (
                                                                                                <label cssClasses={["vpn-live"]} label="On" />
                                                                                            ) : null}
                                                                                        </box>
                                                                                    </button>
                                                                                ))
                                                                            )}
                                                                        </box>
                                                                    </scrolledwindow>
                                                                </box>
                                                            )
                                                        }}
                    </With>
                </box>
            </box>
        </window>
    )
}
