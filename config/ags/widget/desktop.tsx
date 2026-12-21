import Cairo from "cairo"
import GLib from "gi://GLib?version=2.0"
import GObject from "gi://GObject?version=2.0"
import { Astal, Gtk } from "ags/gtk4"
import { With } from "ags"
import { createPoll } from "ags/time"
import app from "ags/gtk4/app"
import { SCRIPTS, jsonPoll, numPoll, type Weather } from "../lib"

function deskTime() {
    const d = new Date()
    const pad = (n: number, w = 2) => String(n).padStart(w, "0")
    const hm = `${pad(d.getHours())}:${pad(d.getMinutes())}`
    const fine = `:${pad(d.getSeconds())}.${pad(d.getMilliseconds(), 3)}`
    const colon = `<span alpha="58%">:</span>`
    const dot = `<span alpha="58%">.</span>`
    return {
        hm,
        fine,
        day: d.toLocaleString("en-US", { weekday: "long" }).toUpperCase(),
        date: d.toLocaleString("en-US", { month: "long", day: "numeric" }),
        markup: `${pad(d.getHours())}${colon}${pad(d.getMinutes())}`,
        fineMarkup: `${colon}${pad(d.getSeconds())}${dot}${pad(d.getMilliseconds(), 3)}`,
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

// Permanent bottom copy is saved here. It stays off on boot until this is true.
// F4 still toggles the overlay copy above windows.
const SHOW_HOME = false
const HOME_NAMES = ["home-cal", "home-clock", "home-info"]
let homeShown = false

type OverlayCopy = {
    day: string
    clock: string
    fine: string
    date: string
    temp: string
    weather: string
    city: string
    cpu: string
    ram: string
    disk: string
    battery: string
}

type OverlayLabels = {
    day: Gtk.Label | null
    clock: Gtk.Label | null
    fine: Gtk.Label | null
    date: Gtk.Label | null
    temp: Gtk.Label | null
    weather: Gtk.Label | null
    city: Gtk.Label | null
    cpu: Gtk.Label | null
    ram: Gtk.Label | null
    disk: Gtk.Label | null
    battery: Gtk.Label | null
}

const OVERLAY_MS = 240
const OVERLAY_BLUR = 28

class OverlayBlurBox extends Gtk.Box {
    blurRadius = 0

    constructor(params: Gtk.Box.ConstructorProps = {}) {
        super(params)
        this.set_overflow(Gtk.Overflow.VISIBLE)
    }

    vfunc_snapshot(snapshot: Gtk.Snapshot) {
        if (this.blurRadius > 0.2) {
            snapshot.push_blur(this.blurRadius)
            super.vfunc_snapshot(snapshot)
            snapshot.pop()
            return
        }
        super.vfunc_snapshot(snapshot)
    }

    setBlur(radius: number) {
        const next = Math.max(0, radius)
        if (Math.abs(this.blurRadius - next) < 0.04) return
        this.blurRadius = next
        this.queue_draw()
    }
}

GObject.registerClass(OverlayBlurBox)

let overlayWin: Gtk.Window | null = null
let overlayPane: OverlayBlurBox | null = null
let overlayShown = 0
let overlayTarget = 0
let overlayTimer = 0
let overlayTickAt = 0
const overlayLabels: OverlayLabels = {
    day: null,
    clock: null,
    fine: null,
    date: null,
    temp: null,
    weather: null,
    city: null,
    cpu: null,
    ram: null,
    disk: null,
    battery: null,
}

function overlayWanted() {
    try {
        const path = `${GLib.get_user_runtime_dir()}/desk-overlay`
        const [ok, bytes] = GLib.file_get_contents(path)
        if (!ok || !bytes) return false
        return new TextDecoder().decode(bytes).trim() !== "0"
    } catch {
        return false
    }
}

function paint(names: string[], shown: boolean) {
    for (const name of names) {
        const win = app.get_window(name)
        if (!win || win.visible === shown) continue
        win.set_visible(shown)
    }
}

// old requests used to hide the home set. leave these as no-ops.
export function setDeskHold() {}

export function setDeskShow() {
    if (!SHOW_HOME) {
        paint(HOME_NAMES, false)
        homeShown = false
        return
    }
    homeShown = true
    paint(HOME_NAMES, true)
}

// first map. hyprland only calls this when nothing is fullscreen.
export function setHomeShow() {
    if (!SHOW_HOME) {
        paint(HOME_NAMES, false)
        homeShown = false
        return
    }
    if (homeShown) return
    if (HOME_NAMES.some((name) => !app.get_window(name))) return
    paint(HOME_NAMES, true)
    homeShown = true
}

function escapeMarkup(text: string) {
    return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
}

function easeOutCubic(t: number) {
    const x = Math.min(1, Math.max(0, t))
    return 1 - (1 - x) ** 3
}

function liveCopy(): OverlayCopy {
    const now = clock.get()
    return {
        day: now.day,
        clock: now.hm,
        fine: now.fine,
        date: now.date,
        temp: weather.get().temp_c,
        weather: weather.get().text,
        city: weather.get().city,
        cpu: `CPU: ${cpu.get()}%`,
        ram: `RAM: ${memory.get()}%`,
        disk: `Disk: ${disk.get()}%`,
        battery: `Battery: ${battery.get()}%`,
    }
}

function dimMarksMarkup(text: string) {
    let out = ""
    for (const ch of text) {
        const safe = escapeMarkup(ch)
        if (ch === ":" || ch === ".") out += `<span alpha="58%">${safe}</span>`
        else out += safe
    }
    return out
}

function paintCopy(copy: OverlayCopy) {
    overlayLabels.day?.set_text(copy.day)
    overlayLabels.clock?.set_markup(dimMarksMarkup(copy.clock))
    overlayLabels.fine?.set_markup(dimMarksMarkup(copy.fine))
    overlayLabels.date?.set_text(copy.date)
    overlayLabels.temp?.set_text(copy.temp)
    overlayLabels.weather?.set_text(copy.weather)
    overlayLabels.city?.set_text(copy.city)
    overlayLabels.cpu?.set_text(copy.cpu)
    overlayLabels.ram?.set_text(copy.ram)
    overlayLabels.disk?.set_text(copy.disk)
    overlayLabels.battery?.set_text(copy.battery)
}

function paintLive() {
    paintCopy(liveCopy())
}

function paintMotion(progress: number) {
    const shown = easeOutCubic(progress)
    overlayPane?.set_opacity(shown)
    overlayPane?.setBlur(OVERLAY_BLUR * (1 - shown))
}

function stopOverlayTimer() {
    if (!overlayTimer) return
    GLib.source_remove(overlayTimer)
    overlayTimer = 0
}

function finishOverlay() {
    overlayShown = overlayTarget
    paintMotion(overlayShown)
    if (overlayTarget === 1) {
        paintLive()
        startOverlayTimer()
        return
    }
    overlayWin?.set_visible(false)
    overlayTimer = 0
}

function tickOverlay() {
    const now = GLib.get_monotonic_time()
    const dt = Math.max(0, (now - overlayTickAt) / 1_000_000)
    overlayTickAt = now
    if (overlayShown === overlayTarget) {
        if (overlayTarget === 1) {
            paintLive()
            return GLib.SOURCE_CONTINUE
        }
        overlayTimer = 0
        return GLib.SOURCE_REMOVE
    }
    const step = dt / (OVERLAY_MS / 1000)
    if (overlayShown < overlayTarget) overlayShown = Math.min(overlayTarget, overlayShown + step)
    else overlayShown = Math.max(overlayTarget, overlayShown - step)
    paintLive()
    paintMotion(overlayShown)
    if (overlayShown === overlayTarget) {
        finishOverlay()
        if (overlayTarget === 1) return GLib.SOURCE_CONTINUE
        overlayTimer = 0
        return GLib.SOURCE_REMOVE
    }
    return GLib.SOURCE_CONTINUE
}

function startOverlayTimer() {
    overlayTickAt = GLib.get_monotonic_time()
    if (overlayTimer) return
    overlayTimer = GLib.timeout_add(GLib.PRIORITY_DEFAULT, 16, tickOverlay)
}

export function setOverlay(on: boolean) {
    overlayTarget = on ? 1 : 0
    if (!overlayWin) return
    if (on) overlayWin.set_visible(true)
    if (overlayShown === overlayTarget) {
        finishOverlay()
        return
    }
    paintLive()
    paintMotion(overlayShown)
    startOverlayTimer()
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

function OverlayFace() {
    return (
        <box
            cssClasses={["over-face"]}
            hexpand
            vexpand
            halign={Gtk.Align.FILL}
            valign={Gtk.Align.FILL}
            $={(self) => {
                self.set_overflow(Gtk.Overflow.VISIBLE)
            }}
        >
            <OverlayBlurBox
                cssClasses={["over-center"]}
                orientation={Gtk.Orientation.VERTICAL}
                halign={Gtk.Align.CENTER}
                valign={Gtk.Align.CENTER}
                hexpand
                vexpand
                $={(self) => {
                    overlayPane = self
                    paintMotion(overlayShown)
                }}
            >
                <label
                    cssClasses={["over-day"]}
                    halign={Gtk.Align.CENTER}
                    xalign={0.5}
                    useMarkup
                    $={(self) => {
                        overlayLabels.day = self
                    }}
                />
                <box halign={Gtk.Align.CENTER} valign={Gtk.Align.END}>
                    <label
                        cssClasses={["over-clock"]}
                        halign={Gtk.Align.END}
                        useMarkup
                        $={(self) => {
                            overlayLabels.clock = self
                        }}
                    />
                    <label
                        cssClasses={["over-clock-fine"]}
                        halign={Gtk.Align.START}
                        valign={Gtk.Align.END}
                        useMarkup
                        $={(self) => {
                            overlayLabels.fine = self
                        }}
                    />
                </box>
                <label
                    cssClasses={["over-date"]}
                    halign={Gtk.Align.CENTER}
                    xalign={0.5}
                    useMarkup
                    $={(self) => {
                        overlayLabels.date = self
                    }}
                />
                <box cssClasses={["over-stats"]} spacing={28} halign={Gtk.Align.CENTER}>
                    <box orientation={Gtk.Orientation.VERTICAL} halign={Gtk.Align.END}>
                        <label
                            cssClasses={["over-temp"]}
                            halign={Gtk.Align.END}
                            xalign={1}
                            useMarkup
                            $={(self) => {
                                overlayLabels.temp = self
                            }}
                        />
                        <label
                            cssClasses={["over-muted"]}
                            halign={Gtk.Align.END}
                            xalign={1}
                            useMarkup
                            $={(self) => {
                                overlayLabels.weather = self
                            }}
                        />
                        <label
                            cssClasses={["over-muted"]}
                            halign={Gtk.Align.END}
                            xalign={1}
                            useMarkup
                            $={(self) => {
                                overlayLabels.city = self
                            }}
                        />
                    </box>
                    <box orientation={Gtk.Orientation.VERTICAL} spacing={4} valign={Gtk.Align.CENTER}>
                        <label
                            cssClasses={["over-stat"]}
                            halign={Gtk.Align.START}
                            useMarkup
                            $={(self) => {
                                overlayLabels.cpu = self
                            }}
                        />
                        <label
                            cssClasses={["over-stat"]}
                            halign={Gtk.Align.START}
                            useMarkup
                            $={(self) => {
                                overlayLabels.ram = self
                            }}
                        />
                        <label
                            cssClasses={["over-stat"]}
                            halign={Gtk.Align.START}
                            useMarkup
                            $={(self) => {
                                overlayLabels.disk = self
                            }}
                        />
                        <label
                            cssClasses={["over-stat"]}
                            halign={Gtk.Align.START}
                            useMarkup
                            $={(self) => {
                                overlayLabels.battery = self
                            }}
                        />
                    </box>
                </box>
            </OverlayBlurBox>
        </box>
    )
}

function OverlayWindow({ shown }: { shown: boolean }) {
    return (
        <window
            name="over-face"
            namespace="ags-overlay"
            application={app}
            visible={false}
            exclusivity={Astal.Exclusivity.IGNORE}
            layer={Astal.Layer.OVERLAY}
            keymode={Astal.Keymode.NONE}
            anchor={
                Astal.WindowAnchor.TOP |
                Astal.WindowAnchor.BOTTOM |
                Astal.WindowAnchor.LEFT |
                Astal.WindowAnchor.RIGHT
            }
            $={(self) => {
                overlayWin = self
                self.set_layer(Astal.Layer.OVERLAY)
                self.set_overflow(Gtk.Overflow.VISIBLE)
                passClicks(self)
                if (shown) {
                    overlayShown = 1
                    overlayTarget = 1
                    self.set_visible(true)
                    paintLive()
                    paintMotion(1)
                    startOverlayTimer()
                } else {
                    paintMotion(0)
                }
            }}
        >
            <OverlayFace />
        </window>
    )
}

export function Desktop() {
    const user = GLib.get_user_name()
    const cal = createPoll(buildCalendar(), 60 * 1000, () => buildCalendar())
    const over = overlayWanted()

    return [
        <window {...shell("home-cal", "ags-desk", Astal.Layer.BOTTOM, Astal.WindowAnchor.LEFT, { left: 28 }, false)}>
            <CalendarPane cal={cal} />
        </window>,
        <window {...shell("home-clock", "ags-desk", Astal.Layer.BOTTOM, Astal.WindowAnchor.TOP | Astal.WindowAnchor.RIGHT, { top: 22, right: 28 }, false)}>
            <ClockPane user={user} />
        </window>,
        <window {...shell("home-info", "ags-desk", Astal.Layer.BOTTOM, Astal.WindowAnchor.BOTTOM | Astal.WindowAnchor.RIGHT, { bottom: 28, right: 28 }, false)}>
            <InfoPane />
        </window>,
        <OverlayWindow shown={over} />,
    ]
}
