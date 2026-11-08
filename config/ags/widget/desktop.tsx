import Cairo from "cairo"
import GLib from "gi://GLib?version=2.0"
import { Astal, Gtk } from "ags/gtk4"
import { With } from "ags"
import { createPoll } from "ags/time"
import app from "ags/gtk4/app"
import { SCRIPTS, jsonPoll, numPoll, type Weather } from "../lib"

function deskTime() {
    const d = new Date()
    const pad = (n: number, w = 2) => String(n).padStart(w, "0")
    return {
        hm: `${pad(d.getHours())}:${pad(d.getMinutes())}`,
        fine: `:${pad(d.getSeconds())}.${pad(d.getMilliseconds(), 3)}`,
    }
}

const clock = createPoll(deskTime(), 16, deskTime)
const weather = jsonPoll<Weather>(
    { icon: "☁", temp: "--", temp_c: "--", text: "", city: "" },
    60000,
    `python3 "${SCRIPTS}/panel-weather.py"`,
)
const cpu = numPoll(0, 3000, `"${SCRIPTS}/get-cpu.sh"`)
const memory = numPoll(0, 10000, `"${SCRIPTS}/get-memory.sh"`)
const disk = numPoll(0, 60000, `"${SCRIPTS}/get-disk.sh" /`)
const battery = numPoll(0, 15000, `cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -n 1`)

type DeskDay = { n: number; today: boolean }
type DeskCal = { month: string; weekday: string; days: DeskDay[] }

function buildCalendar(): DeskCal {
    const now = new Date()
    const today = now.getDate()
    const count = new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate()
    const days: DeskDay[] = []
    for (let n = 1; n <= count; n++) days.push({ n, today: n === today })
    return {
        month: now.toLocaleString("en-US", { month: "short" }),
        weekday: now.toLocaleString("en-US", { weekday: "short" }),
        days,
    }
}

// Two copies. The home set stays on the bottom layer, under windows.
// F4 only shows and hides the overlay copy. It never moves the home set,
// because mapping that layer during fullscreen leaves it invisible.
const HOME_NAMES = ["home-cal", "home-clock", "home-info"]
const OVER_NAMES = ["over-cal", "over-clock", "over-info"]
let homeShown = false
let deskSeq = 0

function overlayWanted() {
    try {
        const path = `${GLib.get_user_runtime_dir()}/desk-overlay`
        const [ok, bytes] = GLib.file_get_contents(path)
        if (!ok || !bytes) return true
        return new TextDecoder().decode(bytes).trim() !== "0"
    } catch {
        return true
    }
}

function paint(names: string[], shown: boolean) {
    for (const name of names) {
        const win = app.get_window(name)
        if (!win || win.visible === shown) continue
        win.set_visible(shown)
    }
}

// Super+click shrinks a tiled or fullscreen window and the home layer
// shows through the gap. Take only that copy down for the drag.
export function setDeskHold() {
    deskSeq++
    paint(HOME_NAMES, false)
}

export function setDeskShow() {
    const n = ++deskSeq
    GLib.timeout_add(GLib.PRIORITY_DEFAULT, 220, () => {
        if (n !== deskSeq) return GLib.SOURCE_REMOVE
        homeShown = true
        paint(HOME_NAMES, true)
        return GLib.SOURCE_REMOVE
    })
}

// First map of the home set. Hyprland calls this only when nothing is fullscreen.
export function setHomeShow() {
    if (homeShown) return
    homeShown = true
    deskSeq++
    paint(HOME_NAMES, true)
}

export function setOverlay(on: boolean) {
    paint(OVER_NAMES, on)
}

function passClicks(win: Gtk.Window) {
    const apply = () => {
        const surface = win.get_surface()
        if (!surface) return
        try {
            surface.set_input_region(new Cairo.Region())
        } catch (err) {
            printerr(`desk input: ${err}`)
        }
    }
    win.connect("realize", apply)
    win.connect("map", apply)
}

function shell(
    name: string,
    namespace: string,
    layer: Astal.Layer,
    anchor: number,
    margins: { top?: number; bottom?: number; left?: number; right?: number },
    shown: boolean,
) {
    return {
        name,
        namespace,
        application: app,
        exclusivity: Astal.Exclusivity.IGNORE,
        layer,
        keymode: Astal.Keymode.NONE,
        anchor,
        marginTop: margins.top ?? 0,
        marginBottom: margins.bottom ?? 0,
        marginLeft: margins.left ?? 0,
        marginRight: margins.right ?? 0,
        visible: false,
        $: (self: Gtk.Window) => {
            self.set_layer(layer)
            passClicks(self)
            if (shown) self.set_visible(true)
        },
    }
}

function CalendarPane({ cal }: { cal: ReturnType<typeof createPoll<DeskCal>> }) {
    return (
        <With value={cal}>
            {(c) => (
                <box cssClasses={["desk-cal"]} orientation={Gtk.Orientation.VERTICAL} spacing={2} halign={Gtk.Align.START}>
                    {c.days.map((day) => (
                        <box halign={Gtk.Align.START} spacing={8}>
                            <label
                                cssClasses={day.today ? ["desk-date-num"] : ["desk-day"]}
                                halign={Gtk.Align.CENTER}
                                xalign={0.5}
                                widthRequest={56}
                                label={String(day.n)}
                            />
                            {day.today && (
                                <box orientation={Gtk.Orientation.VERTICAL} valign={Gtk.Align.CENTER}>
                                    <label cssClasses={["desk-date-text"]} halign={Gtk.Align.START} xalign={0} label={c.month} />
                                    <label cssClasses={["desk-date-text"]} halign={Gtk.Align.START} xalign={0} label={c.weekday} />
                                </box>
                            )}
                        </box>
                    ))}
                </box>
            )}
        </With>
    )
}

function ClockPane({ user }: { user: string }) {
    return (
        <box orientation={Gtk.Orientation.VERTICAL} halign={Gtk.Align.END}>
            <label cssClasses={["desk-user"]} halign={Gtk.Align.END} xalign={1} label={user} />
            <box halign={Gtk.Align.END}>
                <label cssClasses={["desk-clock"]} halign={Gtk.Align.END} xalign={1} label={clock((c) => c.hm)} />
                <label
                    cssClasses={["desk-clock-fine"]}
                    halign={Gtk.Align.END}
                    valign={Gtk.Align.END}
                    xalign={1}
                    label={clock((c) => c.fine)}
                />
            </box>
        </box>
    )
}

function InfoPane() {
    return (
        <box cssClasses={["desk-info"]} halign={Gtk.Align.END}>
            <box spacing={18} halign={Gtk.Align.END}>
                <box orientation={Gtk.Orientation.VERTICAL} halign={Gtk.Align.END}>
                    <label cssClasses={["desk-temp"]} halign={Gtk.Align.END} label={weather((w) => w.temp_c)} />
                    <label cssClasses={["desk-muted"]} halign={Gtk.Align.END} label={weather((w) => w.text)} />
                    <label cssClasses={["desk-muted"]} halign={Gtk.Align.END} label={weather((w) => w.city)} />
                </box>
                <box orientation={Gtk.Orientation.VERTICAL} spacing={4}>
                    <label cssClasses={["desk-stat", "desk-cpu"]} halign={Gtk.Align.START} label={cpu((v) => `CPU: ${v}%`)} />
                    <label cssClasses={["desk-stat", "desk-ram"]} halign={Gtk.Align.START} label={memory((v) => `RAM: ${v}%`)} />
                    <label cssClasses={["desk-stat", "desk-disk"]} halign={Gtk.Align.START} label={disk((v) => `Disk: ${v}%`)} />
                    <label cssClasses={["desk-stat", "desk-battery"]} halign={Gtk.Align.START} label={battery((v) => `Battery: ${v}%`)} />
                </box>
            </box>
        </box>
    )
}

export function Desktop() {
    const user = GLib.get_user_name()
    const cal = createPoll(buildCalendar(), 60 * 1000, () => buildCalendar())
    const over = overlayWanted()
    const copies = [
        { prefix: "home", namespace: "ags-desk", layer: Astal.Layer.BOTTOM, shown: false },
        { prefix: "over", namespace: "ags-overlay", layer: Astal.Layer.OVERLAY, shown: over },
    ]

    return copies.flatMap((copy) => [
        <window {...shell(`${copy.prefix}-cal`, copy.namespace, copy.layer, Astal.WindowAnchor.LEFT, { left: 28 }, copy.shown)}>
            <CalendarPane cal={cal} />
        </window>,
        <window {...shell(`${copy.prefix}-clock`, copy.namespace, copy.layer, Astal.WindowAnchor.TOP | Astal.WindowAnchor.RIGHT, { top: 22, right: 28 }, copy.shown)}>
            <ClockPane user={user} />
        </window>,
        <window {...shell(`${copy.prefix}-info`, copy.namespace, copy.layer, Astal.WindowAnchor.BOTTOM | Astal.WindowAnchor.RIGHT, { bottom: 28, right: 28 }, copy.shown)}>
            <InfoPane />
        </window>,
    ])
}
