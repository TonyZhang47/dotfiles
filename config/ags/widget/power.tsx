import { Astal, Gdk, Gtk } from "ags/gtk4"
import { createPoll } from "ags/time"
import { createState } from "ags"
import { monitorFile } from "ags/file"
import { execAsync } from "ags/process"
import app from "ags/gtk4/app"
import { CONFIG, HOME, SCRIPTS, run, script } from "../lib"

type Face = { time: string; date: string; greet: string }

const ACTIONS = [
    { label: "Shutdown", icon: "system-shutdown-symbolic", cmd: ["systemctl", "poweroff"] },
    { label: "Reboot", icon: "system-reboot-symbolic", cmd: ["systemctl", "reboot"] },
    { label: "Lock", icon: "system-lock-screen-symbolic", cmd: null },
    { label: "Sleep", icon: "weather-clear-night-symbolic", cmd: ["systemctl", "suspend"] },
] as const

function faceNow(): Face {
    const d = new Date()
    const pad = (n: number) => String(n).padStart(2, "0")
    const hour = d.getHours()
    const greet =
        hour < 5 ? "Good Night" : hour < 12 ? "Good Morning" : hour < 18 ? "Good Afternoon" : "Good Evening"
    const weekday = d.toLocaleDateString("en-US", { weekday: "long" }).toUpperCase()
    const month = d.toLocaleDateString("en-US", { month: "long" }).toUpperCase()
    return {
        // Iosevka draws the colon low. rise is in 1024ths of a point, tuned for the 84px clock.
        time: `${pad(hour)}<span rise="9247">:</span>${pad(d.getMinutes())}`,
        date: `${weekday}, ${month} ${pad(d.getDate())}`,
        greet,
    }
}

const face = createPoll(faceNow(), 1000, faceNow)
const [sel, setSel] = createState(2)
const [bg, setBg] = createState("")

let open = false

export function powerNames() {
    return app.get_monitors().map((_, i) => (i === 0 ? "power" : `power-${i}`))
}

export function powerOpen() {
    const win = app.get_window("power")
    return Boolean(win?.visible)
}

function loadBg() {
    execAsync(["bash", `${SCRIPTS}/power-bg.sh`])
        .then((out) => {
            const path = out.trim()
            if (path) setBg(path)
        })
        .catch((err) => printerr(`power background: ${err}`))
}

export function setPower(shown: boolean) {
    open = shown
    if (shown) setSel(2)
    for (const name of powerNames()) {
        const win = app.get_window(name)
        if (win && win.visible !== shown) win.visible = shown
    }
    if (shown) loadBg()
}

function hide() {
    setPower(false)
}

function act(index: number) {
    const item = ACTIONS[index]
    if (!item) return
    hide()
    if (item.label === "Lock") {
        script("lock.sh")
        return
    }
    if (item.cmd) run([...item.cmd])
}

function onKey(keyval: number) {
    if (keyval === Gdk.KEY_Escape) {
        hide()
        return true
    }
    if (keyval === Gdk.KEY_Left) {
        setSel((i) => (i + ACTIONS.length - 1) % ACTIONS.length)
        return true
    }
    if (keyval === Gdk.KEY_Right || keyval === Gdk.KEY_Tab) {
        setSel((i) => (i + 1) % ACTIONS.length)
        return true
    }
    if (keyval === Gdk.KEY_Return || keyval === Gdk.KEY_KP_Enter) {
        act(sel.peek())
        return true
    }
    if (keyval >= Gdk.KEY_1 && keyval <= Gdk.KEY_4) {
        act(keyval - Gdk.KEY_1)
        return true
    }
    return false
}

function Screen({ index, monitor }: { index: number; monitor: Gdk.Monitor }) {
    const name = index === 0 ? "power" : `power-${index}`
    return (
        <window
            name={name}
            namespace="ags-power"
            gdkmonitor={monitor}
            application={app}
            visible={false}
            exclusivity={Astal.Exclusivity.IGNORE}
            layer={Astal.Layer.OVERLAY}
            keymode={index === 0 ? Astal.Keymode.EXCLUSIVE : Astal.Keymode.NONE}
            anchor={
                Astal.WindowAnchor.TOP |
                Astal.WindowAnchor.BOTTOM |
                Astal.WindowAnchor.LEFT |
                Astal.WindowAnchor.RIGHT
            }
            $={(self) => {
                if (index !== 0) return
                const keys = new Gtk.EventControllerKey()
                keys.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
                keys.connect("key-pressed", (_ctrl, keyval) => onKey(keyval))
                self.add_controller(keys)
                self.connect("notify::visible", () => {
                    if (self.visible === open) return
                    setPower(self.visible)
                })
            }}
        >
            <overlay>
                <Gtk.Picture
                    cssClasses={["power-photo"]}
                    hexpand
                    vexpand
                    contentFit={Gtk.ContentFit.COVER}
                    paintable={bg((path) => (path ? Gdk.Texture.new_from_filename(path) : null))}
                />
                <box
                    $type="overlay"
                    cssClasses={["power-dim"]}
                    hexpand
                    vexpand
                    halign={Gtk.Align.FILL}
                    valign={Gtk.Align.FILL}
                    $={(dim) => {
                        const click = new Gtk.GestureClick()
                        click.connect("pressed", () => hide())
                        dim.add_controller(click)
                    }}
                />
                <box
                    $type="overlay"
                    cssClasses={["power-center"]}
                    orientation={Gtk.Orientation.VERTICAL}
                    halign={Gtk.Align.CENTER}
                    valign={Gtk.Align.CENTER}
                    spacing={18}
                >
                    <label cssClasses={["power-time"]} useMarkup label={face((f) => f.time)} />
                    <label cssClasses={["power-date"]} label={face((f) => f.date)} />
                    <label cssClasses={["power-greet"]} label={face((f) => f.greet)} />
                    <box cssClasses={["power-row"]} spacing={18} halign={Gtk.Align.CENTER} hexpand={false}>
                        {ACTIONS.map((item, index) => (
                            <box
                                widthRequest={112}
                                orientation={Gtk.Orientation.VERTICAL}
                                spacing={10}
                                halign={Gtk.Align.CENTER}
                                hexpand={false}
                            >
                                <button
                                    widthRequest={112}
                                    heightRequest={112}
                                    cssClasses={sel((i) =>
                                        i === index ? ["power-btn", "power-btn-on"] : ["power-btn"],
                                    )}
                                    focusable={false}
                                    canFocus={false}
                                    hexpand={false}
                                    halign={Gtk.Align.CENTER}
                                    onClicked={() => act(index)}
                                    $={(btn) => {
                                        const motion = new Gtk.EventControllerMotion()
                                        motion.connect("enter", () => setSel(index))
                                        btn.add_controller(motion)
                                    }}
                                >
                                    <box
                                        orientation={Gtk.Orientation.VERTICAL}
                                        spacing={10}
                                        halign={Gtk.Align.CENTER}
                                        valign={Gtk.Align.CENTER}
                                    >
                                        <image
                                            cssClasses={["power-icon"]}
                                            iconName={item.icon}
                                            pixelSize={26}
                                            halign={Gtk.Align.CENTER}
                                        />
                                        <label
                                            cssClasses={["power-label"]}
                                            label={item.label}
                                            halign={Gtk.Align.CENTER}
                                            xalign={0.5}
                                        />
                                    </box>
                                </button>
                                <label
                                    cssClasses={["power-mark"]}
                                    label="────"
                                    halign={Gtk.Align.CENTER}
                                    hexpand={false}
                                    visible={sel((i) => i === index)}
                                />
                            </box>
                        ))}
                    </box>
                </box>
            </overlay>
        </window>
    )
}

export function Power() {
    const refresh = () => {
        if (open) loadBg()
    }
    monitorFile(`${HOME}/.config/wallpapers/.current`, refresh)
    monitorFile(`${CONFIG}/colors.scss`, refresh)
    return app.get_monitors().map((monitor, index) => <Screen index={index} monitor={monitor} />)
}
