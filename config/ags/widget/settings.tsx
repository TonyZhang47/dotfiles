import GLib from "gi://GLib?version=2.0"
import { Astal, Gdk, Gtk } from "ags/gtk4"
import { createState, For, With, type Accessor } from "ags"
import { exec, execAsync } from "ags/process"
import app from "ags/gtk4/app"
import { SCRIPTS, run } from "../lib"

type Look = {
    gaps_in: number
    gaps_out: number
    rounding: number
    border_size: number
    blur: boolean
    blur_size: number
    blur_passes: number
    animations: boolean
    shadow: boolean
    cursor_size: number
    repeat_rate: number
    repeat_delay: number
    sensitivity: number
    kb_variant: string
    accel_profile: string
    natural_scroll: boolean
    tap_to_click: boolean
    scroll_factor: number
    vrr: number
    night_temp: number
    wallpaper_transition: string
    wallpaper_duration: number
    idle_dim: number
    idle_lock: number
    idle_sleep: number
}

type Net = { ssid: string; signal: number; security: string; active: boolean; saved: boolean }
type Device = { mac: string; name: string; connected: boolean; paired: boolean }
type System = {
    wifi_on: boolean
    ethernet: string
    wifi: Net[]
    bt_on: boolean
    bt: Device[]
    volume: number
    muted: boolean
    mic: number
    mic_muted: boolean
    sink: string
    source: string
    brightness: number
    battery: number
    battery_status: string
    time_left: string
    profile: string
    profiles: string[]
    idle: boolean
    dnd: boolean
    now: string
    timezone: string
    ntp: boolean
    host: string
    user: string
    os: string
    kernel: string
    cpu: string
    mem: string
    disk: string
    uptime: string
    desktop: string
}

type Mode = { res: string; rate: number }
type Panel = {
    name: string
    model: string
    res: string
    rate: number
    scale: number
    modes: Mode[]
    pickRes: string
    pickRate: number
    pickScale: number
}

const FALLBACK: Look = {
    gaps_in: 9,
    gaps_out: 18,
    rounding: 14,
    border_size: 0,
    blur: true,
    blur_size: 5,
    blur_passes: 2,
    animations: true,
    shadow: true,
    cursor_size: 20,
    repeat_rate: 25,
    repeat_delay: 300,
    sensitivity: 1,
    kb_variant: "dvorak",
    accel_profile: "flat",
    natural_scroll: false,
    tap_to_click: true,
    scroll_factor: 0.2,
    vrr: 2,
    night_temp: 3500,
    wallpaper_transition: "random",
    wallpaper_duration: 1.8,
    idle_dim: 60,
    idle_lock: 300,
    idle_sleep: 1800,
}

const EMPTY_SYSTEM: System = {
    wifi_on: false,
    ethernet: "",
    wifi: [],
    bt_on: false,
    bt: [],
    volume: 0,
    muted: false,
    mic: 0,
    mic_muted: false,
    sink: "",
    source: "",
    brightness: 0,
    battery: 0,
    battery_status: "",
    time_left: "",
    profile: "",
    profiles: [],
    idle: false,
    dnd: false,
    now: "",
    timezone: "",
    ntp: false,
    host: "",
    user: "",
    os: "",
    kernel: "",
    cpu: "",
    mem: "",
    disk: "",
    uptime: "",
    desktop: "",
}

const SECTIONS: Array<[string, string, string]> = [
    ["network", "Network", "󰤨"],
    ["bluetooth", "Bluetooth", "󰂯"],
    ["sound", "Sound", "󰕾"],
    ["power", "Power", "󰚥"],
    ["display", "Display", "󰍹"],
    ["wallpaper", "Wallpaper", "󰸉"],
    ["appearance", "Appearance", "󰏘"],
    ["input", "Input", "󰌌"],
    ["notifications", "Notifications", "󰂚"],
    ["keybinds", "Keybinds", "󰌓"],
    ["about", "About", "󰋗"],
]

const TRANSITIONS: Array<[string, string]> = [
    ["fade", "Fade"],
    ["grow", "Circle"],
    ["outer", "Shrink"],
    ["center", "Center"],
    ["wipe", "Wipe"],
    ["wave", "Wave"],
    ["slide", "Slide"],
    ["random", "Random"],
]

const SCALE_CHOICES = [1, 1.25, 1.5, 1.75, 2, 2.5, 3]

const BIND_GROUPS: Array<[string, Array<[string, string]>]> = [
    [
        "Open",
        [
            ["Super + Space", "Search apps"],
            ["Super + Shift + Space", "Run a command"],
            ["Super + ,", "Terminal"],
            ["Super + T", "Browser"],
            ["Super + E", "Files"],
            ["Super + J", "Music"],
            ["Super + ;", "Notion"],
        ],
    ],
    [
        "Windows",
        [
            ["Super + '", "Close window"],
            ["Super + H", "Float"],
            ["Super + B", "Fullscreen"],
            ["Super + P", "Pseudo tile"],
            ["Super + M / Z / V / W", "Focus left / right / up / down"],
            ["Super + Shift + M / Z / W / V", "Move left / right / down / up"],
            ["Super + drag", "Move window"],
            ["Super + Shift + drag", "Resize window"],
            ["Super + Tab", "Window switcher"],
            ["Alt + Tab", "Last window"],
            ["Super + arrows", "Send Alt+arrow to the app"],
        ],
    ],
    [
        "Workspaces",
        [
            ["Super + 1…0", "Go to workspace"],
            ["Super + Shift + 1…0", "Move window to workspace"],
            ["Super + scroll", "Next or previous workspace"],
        ],
    ],
    [
        "System",
        [
            ["Super + L", "Power screen"],
            ["Super + F", "VPN"],
            ["Super + D", "Wi-Fi"],
            ["Super + I", "Bluetooth"],
            ["Super + C", "Idle lock"],
            ["Super + R", "Warm light"],
            ["Super + G", "Light or dark"],
            ["Super + Shift + ,", "Settings"],
            ["Super + Shift + N", "Notifications"],
            ["Escape", "Dismiss a notification, or close this window"],
            ["Super + Shift + T", "Wallpapers"],
            ["Super + Alt + V", "Clipboard"],
            ["Super + S", "Screenshot to clipboard"],
            ["Super + Shift + S", "Save screenshot"],
            ["Alt + S", "Copy text from a region"],
            ["Super + Shift + A", "System specs"],
        ],
    ],
]

function duration(seconds: number) {
    if (seconds < 90) return `${seconds}s`
    const minutes = Math.round(seconds / 60)
    if (minutes < 60) return `${minutes} min`
    const hours = Math.floor(minutes / 60)
    const rest = minutes % 60
    return rest ? `${hours} h ${rest} min` : `${hours} h`
}

function loadLook(): Look {
    try {
        return { ...FALLBACK, ...JSON.parse(exec(["python3", `${SCRIPTS}/settings.py`, "get"])) }
    } catch {
        return FALLBACK
    }
}

function ratesFor(modes: Mode[], res: string) {
    return [...new Set(modes.filter((mode) => mode.res === res).map((mode) => mode.rate))].sort((a, b) => b - a)
}

function scalesFor(res: string) {
    const [w, h] = res.split("x").map(Number)
    if (!w || !h) return [1]
    const fits = SCALE_CHOICES.filter((scale) => {
        const lw = w / scale
        const lh = h / scale
        return Math.abs(lw - Math.round(lw)) < 0.05 && Math.abs(lh - Math.round(lh)) < 0.05
    })
    return fits.length ? fits : [1]
}

function loadPanel(): Panel | null {
    try {
        const items = JSON.parse(exec(["python3", `${SCRIPTS}/settings.py`, "monitors"])) as Array<{
            name: string
            model: string
            res: string
            rate: number
            scale: number
            modes: Mode[]
        }>
        const item = items.find((mon) => mon.name === "eDP-1") ?? items[0]
        if (!item) return null
        return {
            ...item,
            pickRes: item.res,
            pickRate: item.rate,
            pickScale: item.scale,
        }
    } catch {
        return null
    }
}

function Chip({
    on,
    label,
    onClicked,
}: {
    on: boolean | Accessor<boolean>
    label: string | Accessor<string>
    onClicked: () => void
}) {
    const cssClasses =
        typeof on === "boolean"
            ? on
                ? ["set-chip", "set-chip-on"]
                : ["set-chip"]
            : on((active) => (active ? ["set-chip", "set-chip-on"] : ["set-chip"]))
    return (
        <button cssClasses={cssClasses} halign={Gtk.Align.START} onClicked={onClicked}>
            <label label={label} />
        </button>
    )
}

function rowsOf<T>(items: T[], size: number) {
    const rows: T[][] = []
    for (let i = 0; i < items.length; i += size) rows.push(items.slice(i, i + size))
    return rows
}

function SliderRow({
    name,
    value,
    text,
    min,
    max,
    step,
    onChange,
}: {
    name: string
    value: Accessor<number>
    text: Accessor<string>
    min: number
    max: number
    step: number
    onChange: (value: number) => void
}) {
    return (
        <box cssClasses={["set-row"]} spacing={10}>
            <label cssClasses={["set-name"]} label={name} />
            <slider
                cssClasses={["slider-bar"]}
                hexpand
                min={min}
                max={max}
                step={step}
                value={value}
                onChangeValue={(_self, _scroll, next) => {
                    onChange(next)
                    return false
                }}
            />
            <label cssClasses={["set-val"]} label={text} />
        </box>
    )
}

function Fact({ name, value }: { name: string; value: string | Accessor<string> }) {
    return (
        <box cssClasses={["set-row"]} spacing={12}>
            <label cssClasses={["settings-key"]} label={name} />
            <label cssClasses={["set-note"]} hexpand halign={Gtk.Align.START} wrap label={value} />
        </box>
    )
}

function systemCmd(args: string[]) {
    return execAsync(["python3", `${SCRIPTS}/system.py`, ...args]).catch(() => "")
}

export function Settings() {
    const [section, setSection] = createState("display")
    const [look, setLook] = createState(loadLook())
    const [panel, setPanel] = createState<Panel | null>(null)
    const [system, setSystem] = createState(EMPTY_SYSTEM)
    const [nets, setNets] = createState<Net[]>([])
    const [devices, setDevices] = createState<Device[]>([])
    const [passSsid, setPassSsid] = createState("")
    const [passBuf, setPassBuf] = createState("")
    let timer = 0
    let wantPreview = false
    let poll = 0
    let busy = false
    let holdUntil = 0
    let pageScroll: Gtk.ScrolledWindow | null = null

    const refreshSystem = () => {
        if (busy) return
        busy = true
        systemCmd(["snapshot"])
            .then((out) => {
                if (!out) return
                const next = JSON.parse(out) as System
                const prev = system.peek()
                if (Date.now() < holdUntil) {
                    next.volume = prev.volume
                    next.muted = prev.muted
                    next.mic = prev.mic
                    next.mic_muted = prev.mic_muted
                    next.brightness = prev.brightness
                }
                setSystem(next)
                setNets(next.wifi)
                setDevices(next.bt)
            })
            .catch(() => {})
            .finally(() => {
                busy = false
            })
    }

    const hold = () => {
        holdUntil = Date.now() + 900
    }

    const commit = (patch: Partial<Look>, preview = false) => {
        const prev = look.peek()
        const changed = (Object.keys(patch) as Array<keyof Look>).some((key) => prev[key] !== patch[key])
        if (!changed && !preview) return
        if (changed) setLook({ ...prev, ...patch })
        wantPreview = wantPreview || preview
        if (timer) GLib.source_remove(timer)
        timer = GLib.timeout_add(GLib.PRIORITY_DEFAULT, preview ? 0 : 90, () => {
            timer = 0
            const args = ["python3", `${SCRIPTS}/settings.py`, "set", JSON.stringify(look.peek())]
            if (wantPreview) args.push("--preview")
            wantPreview = false
            run(args)
            return GLib.SOURCE_REMOVE
        })
    }

    const mon = app.get_monitors()[0]
    const geo = mon?.get_geometry()
    const width = 860
    const height = 680
    const marginLeft = Math.max(12, Math.round(((geo?.width ?? 1280) - width) / 2))
    const marginTop = Math.max(24, Math.round(((geo?.height ?? 800) - height) / 2.3))

    return (
        <window
            name="settings"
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
                const keys = new Gtk.EventControllerKey()
                keys.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
                keys.connect("key-pressed", (_ctrl, keyval) => {
                    if (passSsid.peek()) {
                        if (keyval === Gdk.KEY_Escape) {
                            setPassSsid("")
                            setPassBuf("")
                            return true
                        }
                        if (keyval === Gdk.KEY_Return || keyval === Gdk.KEY_KP_Enter) {
                            const ssid = passSsid.peek()
                            const password = passBuf.peek()
                            setPassSsid("")
                            setPassBuf("")
                            systemCmd(["wifi", "connect", ssid, password]).then(() => refreshSystem())
                            return true
                        }
                        if (keyval === Gdk.KEY_BackSpace) {
                            setPassBuf(passBuf.peek().slice(0, -1))
                            return true
                        }
                        const code = Gdk.keyval_to_unicode(keyval)
                        if (code >= 32 && code < 127) {
                            setPassBuf(passBuf.peek() + String.fromCharCode(code))
                            return true
                        }
                        return true
                    }
                    if (keyval !== Gdk.KEY_Escape) return false
                    self.visible = false
                    return true
                })
                self.add_controller(keys)
                self.connect("notify::visible", () => {
                    if (!self.visible) {
                        if (poll) GLib.source_remove(poll)
                        poll = 0
                        setPassSsid("")
                        setPassBuf("")
                        return
                    }
                    setLook(loadLook())
                    setPanel(loadPanel())
                    refreshSystem()
                    if (poll) GLib.source_remove(poll)
                    poll = GLib.timeout_add(GLib.PRIORITY_DEFAULT, 3000, () => {
                        refreshSystem()
                        return GLib.SOURCE_CONTINUE
                    })
                })
            }}
        >
            <box cssClasses={["settings-card"]}>
                <box cssClasses={["settings-rail"]} orientation={Gtk.Orientation.VERTICAL} spacing={4}>
                    <box cssClasses={["settings-brand"]} spacing={10}>
                        <label cssClasses={["settings-brand-icon"]} label="󰒓" />
                        <label cssClasses={["set-title"]} label="Settings" />
                    </box>
                    <scrolledwindow vexpand hscrollbarPolicy={Gtk.PolicyType.NEVER}>
                        <box orientation={Gtk.Orientation.VERTICAL} spacing={4}>
                            {SECTIONS.map(([id, label, icon]) => (
                                <button
                                    cssClasses={section((current) =>
                                        current === id ? ["settings-nav", "settings-nav-on"] : ["settings-nav"],
                                    )}
                                    onClicked={() => {
                                        setSection(id)
                                        pageScroll?.get_vadjustment()?.set_value(0)
                                    }}
                                >
                                    <box spacing={10}>
                                        <label cssClasses={["settings-nav-icon"]} label={icon} />
                                        <label
                                            cssClasses={section((current) =>
                                                current === id
                                                    ? ["settings-nav-label", "settings-nav-label-on"]
                                                    : ["settings-nav-label"],
                                            )}
                                            label={label}
                                        />
                                    </box>
                                </button>
                            ))}
                        </box>
                    </scrolledwindow>
                </box>
                <scrolledwindow
                    hexpand
                    vexpand
                    hscrollbarPolicy={Gtk.PolicyType.NEVER}
                    $={(sw) => {
                        pageScroll = sw
                        const child = sw.get_child()
                        if (child instanceof Gtk.Viewport) child.scroll_to_focus = false
                    }}
                >
                    <box cssClasses={["settings-page"]} orientation={Gtk.Orientation.VERTICAL} spacing={12}>
                        <box visible={section((id) => id === "network")} orientation={Gtk.Orientation.VERTICAL} spacing={12}>
                            <label cssClasses={["set-title"]} halign={Gtk.Align.START} label="Network" />
                            <box cssClasses={["set-row"]} spacing={10}>
                                <box orientation={Gtk.Orientation.VERTICAL} hexpand>
                                    <label cssClasses={["set-name"]} halign={Gtk.Align.START} label="Wi-Fi" />
                                    <label
                                        cssClasses={["set-note"]}
                                        halign={Gtk.Align.START}
                                        label={system((item) =>
                                            item.ethernet
                                                ? `Ethernet · ${item.ethernet}`
                                                : item.wifi_on
                                                  ? "On"
                                                  : "Off",
                                        )}
                                    />
                                </box>
                                <Chip
                                    label={system((item) => (item.wifi_on ? "On" : "Off"))}
                                    on={system((item) => item.wifi_on)}
                                    onClicked={() => {
                                        systemCmd(["wifi", system.peek().wifi_on ? "off" : "on"]).then(() => refreshSystem())
                                    }}
                                />
                                <Chip
                                    label="Refresh"
                                    on={false}
                                    onClicked={() => {
                                        systemCmd(["wifi", "rescan"]).then(() => refreshSystem())
                                    }}
                                />
                            </box>
                            <box visible={passSsid((ssid) => ssid !== "")} orientation={Gtk.Orientation.VERTICAL} spacing={4}>
                                <label
                                    cssClasses={["set-head"]}
                                    halign={Gtk.Align.START}
                                    label={passSsid((ssid) => (ssid ? `Password for ${ssid}` : ""))}
                                />
                                <label
                                    cssClasses={["set-title"]}
                                    halign={Gtk.Align.START}
                                    label={passBuf((value) => (value ? "•".repeat(value.length) : "Type the password, then Enter"))}
                                />
                            </box>
                            <label
                                cssClasses={["set-note"]}
                                visible={nets((list) => list.length === 0)}
                                halign={Gtk.Align.START}
                                label="No networks in range"
                            />
                            <For each={nets} id={(item) => item.ssid}>
                                {(item) => (
                                    <button
                                        cssClasses={["set-item"]}
                                        onClicked={() => {
                                            if (item.active) {
                                                systemCmd(["wifi", "disconnect"]).then(() => refreshSystem())
                                                return
                                            }
                                            if (item.security.includes("802.1X") && !item.saved) {
                                                systemCmd(["wifi", "connect", item.ssid])
                                                return
                                            }
                                            if (!item.saved && item.security && item.security !== "--" && item.security !== "OWE") {
                                                setPassBuf("")
                                                setPassSsid(item.ssid)
                                                return
                                            }
                                            systemCmd(["wifi", "connect", item.ssid]).then((out) => {
                                                try {
                                                    const result = JSON.parse(out) as { need_password?: boolean }
                                                    if (result.need_password) {
                                                        setPassBuf("")
                                                        setPassSsid(item.ssid)
                                                        return
                                                    }
                                                } catch {
                                                    /* already connecting */
                                                }
                                                refreshSystem()
                                            })
                                        }}
                                    >
                                        <box spacing={10}>
                                            <label cssClasses={["set-note"]} label={`${item.signal}%`} />
                                            <label cssClasses={["set-name"]} hexpand halign={Gtk.Align.START} label={item.ssid} />
                                            <label
                                                cssClasses={["set-note"]}
                                                label={
                                                    item.active
                                                        ? "Connected"
                                                        : item.saved
                                                          ? "Saved"
                                                          : item.security && item.security !== "--"
                                                            ? "Locked"
                                                            : "Open"
                                                }
                                            />
                                        </box>
                                    </button>
                                )}
                            </For>
                        </box>

                        <box visible={section((id) => id === "bluetooth")} orientation={Gtk.Orientation.VERTICAL} spacing={12}>
                            <label cssClasses={["set-title"]} halign={Gtk.Align.START} label="Bluetooth" />
                            <box spacing={6}>
                                <Chip
                                    label={system((item) => (item.bt_on ? "On" : "Off"))}
                                    on={system((item) => item.bt_on)}
                                    onClicked={() => {
                                        systemCmd(["bt", system.peek().bt_on ? "off" : "on"]).then(() => refreshSystem())
                                    }}
                                />
                                <Chip
                                    label="Scan"
                                    on={false}
                                    onClicked={() => {
                                        systemCmd(["bt", "scan"])
                                        GLib.timeout_add(GLib.PRIORITY_DEFAULT, 8000, () => {
                                            refreshSystem()
                                            return GLib.SOURCE_REMOVE
                                        })
                                    }}
                                />
                            </box>
                            <label
                                cssClasses={["set-note"]}
                                visible={devices((list) => list.length === 0)}
                                halign={Gtk.Align.START}
                                label="No devices yet. Scan to look for some."
                            />
                            <For each={devices} id={(item) => item.mac}>
                                {(item) => (
                                    <button
                                        cssClasses={["set-item"]}
                                        onClicked={() => {
                                            systemCmd(["bt", "toggle", item.mac]).then(() => refreshSystem())
                                        }}
                                    >
                                        <box spacing={10}>
                                            <label cssClasses={["set-name"]} hexpand halign={Gtk.Align.START} label={item.name} />
                                            <label
                                                cssClasses={["set-note"]}
                                                label={item.connected ? "Connected" : item.paired ? "Paired" : "Nearby"}
                                            />
                                        </box>
                                    </button>
                                )}
                            </For>
                        </box>

                        <box visible={section((id) => id === "sound")} orientation={Gtk.Orientation.VERTICAL} spacing={12}>
                            <label cssClasses={["set-title"]} halign={Gtk.Align.START} label="Sound" />
                            <label
                                cssClasses={["set-note"]}
                                halign={Gtk.Align.START}
                                label={system((item) => item.sink || "Output")}
                            />
                            <SliderRow
                                name="Volume"
                                min={0}
                                max={100}
                                step={1}
                                value={system((item) => item.volume)}
                                text={system((item) => (item.muted ? "Muted" : `${item.volume}%`))}
                                onChange={(value) => {
                                    hold()
                                    const level = Math.round(value)
                                    setSystem({ ...system.peek(), volume: level, muted: false })
                                    systemCmd(["audio", "volume", String(level)])
                                }}
                            />
                            <box spacing={6}>
                                <Chip
                                    label={system((item) => (item.muted ? "Unmute" : "Mute"))}
                                    on={system((item) => item.muted)}
                                    onClicked={() => {
                                        hold()
                                        setSystem({ ...system.peek(), muted: !system.peek().muted })
                                        systemCmd(["audio", "mute"]).then(() => refreshSystem())
                                    }}
                                />
                                <Chip label="Mixer" on={false} onClicked={() => systemCmd(["mixer"])} />
                            </box>
                            <label
                                cssClasses={["set-head"]}
                                halign={Gtk.Align.START}
                                label={system((item) => item.source || "Microphone")}
                            />
                            <SliderRow
                                name="Mic"
                                min={0}
                                max={100}
                                step={1}
                                value={system((item) => item.mic)}
                                text={system((item) => (item.mic_muted ? "Muted" : `${item.mic}%`))}
                                onChange={(value) => {
                                    hold()
                                    const level = Math.round(value)
                                    setSystem({ ...system.peek(), mic: level, mic_muted: false })
                                    systemCmd(["audio", "mic", String(level)])
                                }}
                            />
                            <Chip
                                label={system((item) => (item.mic_muted ? "Unmute mic" : "Mute mic"))}
                                on={system((item) => item.mic_muted)}
                                onClicked={() => {
                                    hold()
                                    setSystem({ ...system.peek(), mic_muted: !system.peek().mic_muted })
                                    systemCmd(["audio", "mic-mute"]).then(() => refreshSystem())
                                }}
                            />
                        </box>

                        <box visible={section((id) => id === "power")} orientation={Gtk.Orientation.VERTICAL} spacing={12}>
                            <label cssClasses={["set-title"]} halign={Gtk.Align.START} label="Power" />
                            <Fact
                                name="Battery"
                                value={system((item) => {
                                    const state = item.battery_status || "Unknown"
                                    return item.time_left
                                        ? `${item.battery}% · ${state} · ${item.time_left}`
                                        : `${item.battery}% · ${state}`
                                })}
                            />
                            <Fact name="Mode" value={system((item) => item.profile || "—")} />
                            <SliderRow
                                name="Brightness"
                                min={1}
                                max={100}
                                step={1}
                                value={system((item) => item.brightness)}
                                text={system((item) => `${item.brightness}%`)}
                                onChange={(value) => {
                                    hold()
                                    const level = Math.max(1, Math.round(value))
                                    setSystem({ ...system.peek(), brightness: level })
                                    systemCmd(["brightness", String(level)])
                                }}
                            />
                            <box cssClasses={["set-row"]} spacing={10}>
                                <box orientation={Gtk.Orientation.VERTICAL} hexpand>
                                    <label cssClasses={["set-name"]} halign={Gtk.Align.START} label="Idle lock" />
                                    <label
                                        cssClasses={["set-note"]}
                                        halign={Gtk.Align.START}
                                        label="Dim, lock, then sleep. The lid still locks either way."
                                    />
                                </box>
                                <Chip
                                    label={system((item) => (item.idle ? "On" : "Off"))}
                                    on={system((item) => item.idle)}
                                    onClicked={() => systemCmd(["idle", "toggle"]).then(() => refreshSystem())}
                                />
                            </box>
                            <SliderRow
                                name="Dim"
                                min={30}
                                max={300}
                                step={15}
                                value={look((item) => item.idle_dim)}
                                text={look((item) => duration(item.idle_dim))}
                                onChange={(value) => {
                                    const dim = Math.round(value / 15) * 15
                                    const current = look.peek()
                                    commit({
                                        idle_dim: dim,
                                        idle_lock: Math.max(current.idle_lock, dim + 15),
                                        idle_sleep: Math.max(current.idle_sleep, Math.max(current.idle_lock, dim + 15) + 60),
                                    })
                                }}
                            />
                            <SliderRow
                                name="Lock"
                                min={60}
                                max={1800}
                                step={30}
                                value={look((item) => item.idle_lock)}
                                text={look((item) => duration(item.idle_lock))}
                                onChange={(value) => {
                                    const current = look.peek()
                                    const lock = Math.max(Math.round(value / 30) * 30, current.idle_dim + 15)
                                    commit({
                                        idle_lock: lock,
                                        idle_sleep: Math.max(current.idle_sleep, lock + 60),
                                    })
                                }}
                            />
                            <SliderRow
                                name="Sleep"
                                min={300}
                                max={7200}
                                step={60}
                                value={look((item) => item.idle_sleep)}
                                text={look((item) => duration(item.idle_sleep))}
                                onChange={(value) => {
                                    const current = look.peek()
                                    commit({ idle_sleep: Math.max(Math.round(value / 60) * 60, current.idle_lock + 60) })
                                }}
                            />
                            <box spacing={6}>
                                <Chip label="Lock now" on={false} onClicked={() => systemCmd(["lock"])} />
                                <Chip label="Suspend" on={false} onClicked={() => systemCmd(["suspend"])} />
                            </box>
                        </box>

                        <box visible={section((id) => id === "display")} orientation={Gtk.Orientation.VERTICAL} spacing={12}>
                            <label
                                cssClasses={["set-title"]}
                                halign={Gtk.Align.START}
                                label={panel((p) => (p ? `${p.name}${p.model ? `  ·  ${p.model}` : ""}` : "Display"))}
                            />
                            <With value={panel}>
                                {(p: Panel | null) =>
                                    !p ? (
                                        <label cssClasses={["set-note"]} halign={Gtk.Align.START} label="No monitor found" />
                                    ) : (
                                        <box orientation={Gtk.Orientation.VERTICAL} spacing={12}>
                                            <label cssClasses={["set-head"]} halign={Gtk.Align.START} label="Resolution" />
                                            {rowsOf(
                                                [...new Set(p.modes.map((mode) => mode.res))].length
                                                    ? [...new Set(p.modes.map((mode) => mode.res))]
                                                    : [p.res],
                                                4,
                                            ).map((row) => (
                                                <box spacing={6}>
                                                    {row.map((res) => (
                                                        <Chip
                                                            label={res.replace("x", "×")}
                                                            on={p.pickRes === res}
                                                            onClicked={() => {
                                                                const rates = ratesFor(p.modes, res)
                                                                const scales = scalesFor(res)
                                                                const current = panel.peek() ?? p
                                                                setPanel({
                                                                    ...current,
                                                                    pickRes: res,
                                                                    pickRate: rates.includes(current.pickRate) ? current.pickRate : rates[0] ?? current.pickRate,
                                                                    pickScale: scales.some((scale) => Math.abs(scale - current.pickScale) < 0.02)
                                                                        ? current.pickScale
                                                                        : scales[0],
                                                                })
                                                            }}
                                                        />
                                                    ))}
                                                </box>
                                            ))}
                                            <label cssClasses={["set-head"]} halign={Gtk.Align.START} label="Refresh rate" />
                                            <box spacing={6}>
                                                {(() => {
                                                    const rates = ratesFor(p.modes, p.pickRes)
                                                    if (!rates.includes(p.rate)) rates.push(p.rate)
                                                    return rates.sort((a, b) => b - a)
                                                })().map((rate) => (
                                                    <Chip
                                                        label={`${rate} Hz`}
                                                        on={p.pickRate === rate}
                                                        onClicked={() => {
                                                            const current = panel.peek() ?? p
                                                            setPanel({ ...current, pickRate: rate })
                                                        }}
                                                    />
                                                ))}
                                            </box>
                                            <label cssClasses={["set-head"]} halign={Gtk.Align.START} label="Scale" />
                                            <box spacing={6}>
                                                {scalesFor(p.pickRes).map((scale) => (
                                                    <Chip
                                                        label={`${Math.round(scale * 100)}%`}
                                                        on={Math.abs(p.pickScale - scale) < 0.02}
                                                        onClicked={() => {
                                                            const current = panel.peek() ?? p
                                                            setPanel({ ...current, pickScale: scale })
                                                        }}
                                                    />
                                                ))}
                                            </box>
                                            <label
                                                cssClasses={["set-note"]}
                                                halign={Gtk.Align.START}
                                                label={(() => {
                                                    const [w, h] = p.pickRes.split("x").map(Number)
                                                    const scale = p.pickScale || 1
                                                    return `Looks like ${Math.round(w / scale)}×${Math.round(h / scale)}`
                                                })()}
                                            />
                                            <box cssClasses={["set-row"]} spacing={10}>
                                                <box orientation={Gtk.Orientation.VERTICAL} hexpand>
                                                    <label cssClasses={["set-name"]} halign={Gtk.Align.START} label="Variable refresh rate" />
                                                    <label
                                                        cssClasses={["set-note"]}
                                                        halign={Gtk.Align.START}
                                                        label="Fullscreen only, so games can set the pace"
                                                    />
                                                </box>
                                                <button
                                                    cssClasses={look((s) => (s.vrr === 0 ? ["set-chip"] : ["set-chip", "set-chip-on"]))}
                                                    halign={Gtk.Align.END}
                                                    valign={Gtk.Align.CENTER}
                                                    onClicked={() => commit({ vrr: look.peek().vrr === 0 ? 2 : 0 })}
                                                >
                                                    <label label={look((s) => (s.vrr === 0 ? "Off" : "On"))} />
                                                </button>
                                            </box>
                                            <box>
                                                <button
                                                    cssClasses={
                                                        p.pickRes !== p.res || p.pickRate !== p.rate || Math.abs(p.pickScale - p.scale) > 0.02
                                                            ? ["set-chip", "set-chip-on"]
                                                            : ["set-chip"]
                                                    }
                                                    onClicked={() => {
                                                        const current = panel.peek() ?? p
                                                        run([
                                                            "python3",
                                                            `${SCRIPTS}/settings.py`,
                                                            "display",
                                                            current.name,
                                                            current.pickRes,
                                                            String(current.pickRate),
                                                            String(current.pickScale),
                                                        ])
                                                        setPanel({
                                                            ...current,
                                                            res: current.pickRes,
                                                            rate: current.pickRate,
                                                            scale: current.pickScale,
                                                        })
                                                    }}
                                                >
                                                    <label label="Apply" />
                                                </button>
                                            </box>
                                            <label cssClasses={["set-head"]} halign={Gtk.Align.START} label="Night light" />
                                            <SliderRow
                                                name="Warmth"
                                                min={2500}
                                                max={6500}
                                                step={50}
                                                value={look((s) => s.night_temp)}
                                                text={look((s) => `${s.night_temp} K`)}
                                                onChange={(value) => commit({ night_temp: Math.round(value / 50) * 50 })}
                                            />
                                            <label
                                                cssClasses={["set-note"]}
                                                halign={Gtk.Align.START}
                                                label="Colour temperature while warm light is on (Super+R)"
                                            />
                                        </box>
                                    )
                                }
                            </With>
                        </box>

                        <box visible={section((id) => id === "wallpaper")} orientation={Gtk.Orientation.VERTICAL} spacing={12}>
                            <label cssClasses={["set-title"]} halign={Gtk.Align.START} label="Wallpaper" />
                            <label
                                cssClasses={["set-note"]}
                                halign={Gtk.Align.START}
                                xalign={0}
                                wrap
                                label="Circle and Shrink open from the cursor. Picking one plays it on the current wallpaper."
                            />
                            <box spacing={6} homogeneous>
                                {TRANSITIONS.slice(0, 4).map(([id, label]) => (
                                    <Chip
                                        label={label}
                                        on={look((s) => s.wallpaper_transition === id)}
                                        onClicked={() => commit({ wallpaper_transition: id }, true)}
                                    />
                                ))}
                            </box>
                            <box spacing={6} homogeneous>
                                {TRANSITIONS.slice(4).map(([id, label]) => (
                                    <Chip
                                        label={label}
                                        on={look((s) => s.wallpaper_transition === id)}
                                        onClicked={() => commit({ wallpaper_transition: id }, true)}
                                    />
                                ))}
                            </box>
                            <SliderRow
                                name="Speed"
                                min={0.4}
                                max={3.2}
                                step={0.1}
                                value={look((s) => s.wallpaper_duration)}
                                text={look((s) => `${s.wallpaper_duration.toFixed(1)}s`)}
                                onChange={(value) => commit({ wallpaper_duration: Math.round(value * 10) / 10 })}
                            />
                        </box>

                        <box visible={section((id) => id === "appearance")} orientation={Gtk.Orientation.VERTICAL} spacing={12}>
                            <label cssClasses={["set-title"]} halign={Gtk.Align.START} label="Appearance" />
                            <SliderRow
                                name="Gaps in"
                                min={0}
                                max={30}
                                step={1}
                                value={look((s) => s.gaps_in)}
                                text={look((s) => String(s.gaps_in))}
                                onChange={(value) => commit({ gaps_in: Math.round(value) })}
                            />
                            <SliderRow
                                name="Gaps out"
                                min={0}
                                max={48}
                                step={1}
                                value={look((s) => s.gaps_out)}
                                text={look((s) => String(s.gaps_out))}
                                onChange={(value) => commit({ gaps_out: Math.round(value) })}
                            />
                            <SliderRow
                                name="Rounding"
                                min={0}
                                max={30}
                                step={1}
                                value={look((s) => s.rounding)}
                                text={look((s) => String(s.rounding))}
                                onChange={(value) => commit({ rounding: Math.round(value) })}
                            />
                            <SliderRow
                                name="Border"
                                min={0}
                                max={8}
                                step={1}
                                value={look((s) => s.border_size)}
                                text={look((s) => String(s.border_size))}
                                onChange={(value) => commit({ border_size: Math.round(value) })}
                            />
                            <SliderRow
                                name="Blur"
                                min={1}
                                max={16}
                                step={1}
                                value={look((s) => s.blur_size)}
                                text={look((s) => (s.blur ? String(s.blur_size) : "Off"))}
                                onChange={(value) => commit({ blur_size: Math.round(value), blur: true })}
                            />
                            <SliderRow
                                name="Passes"
                                min={1}
                                max={4}
                                step={1}
                                value={look((s) => s.blur_passes)}
                                text={look((s) => String(s.blur_passes))}
                                onChange={(value) => commit({ blur_passes: Math.round(value), blur: true })}
                            />
                            <SliderRow
                                name="Cursor"
                                min={16}
                                max={40}
                                step={2}
                                value={look((s) => s.cursor_size)}
                                text={look((s) => String(s.cursor_size))}
                                onChange={(value) => commit({ cursor_size: Math.round(value / 2) * 2 })}
                            />
                            <box spacing={6}>
                                <Chip label="Shadow on" on={look((s) => s.shadow)} onClicked={() => commit({ shadow: true })} />
                                <Chip label="Shadow off" on={look((s) => !s.shadow)} onClicked={() => commit({ shadow: false })} />
                            </box>
                            <box spacing={6} homogeneous>
                                <Chip label="Blur on" on={look((s) => s.blur)} onClicked={() => commit({ blur: true })} />
                                <Chip label="Blur off" on={look((s) => !s.blur)} onClicked={() => commit({ blur: false })} />
                                <Chip label="Motion on" on={look((s) => s.animations)} onClicked={() => commit({ animations: true })} />
                                <Chip label="Motion off" on={look((s) => !s.animations)} onClicked={() => commit({ animations: false })} />
                            </box>
                        </box>

                        <box visible={section((id) => id === "input")} orientation={Gtk.Orientation.VERTICAL} spacing={12}>
                            <label cssClasses={["set-title"]} halign={Gtk.Align.START} label="Input" />
                            <label cssClasses={["set-head"]} halign={Gtk.Align.START} label="Keyboard layout" />
                            <box spacing={6}>
                                <Chip
                                    label="Dvorak"
                                    on={look((s) => s.kb_variant === "dvorak")}
                                    onClicked={() => commit({ kb_variant: "dvorak" })}
                                />
                                <Chip
                                    label="US"
                                    on={look((s) => s.kb_variant === "")}
                                    onClicked={() => commit({ kb_variant: "" })}
                                />
                                <Chip
                                    label="Colemak"
                                    on={look((s) => s.kb_variant === "colemak")}
                                    onClicked={() => commit({ kb_variant: "colemak" })}
                                />
                            </box>
                            <box spacing={6}>
                                <Chip
                                    label="Natural scroll"
                                    on={look((s) => s.natural_scroll)}
                                    onClicked={() => commit({ natural_scroll: !look.peek().natural_scroll })}
                                />
                                <Chip
                                    label="Tap to click"
                                    on={look((s) => s.tap_to_click)}
                                    onClicked={() => commit({ tap_to_click: !look.peek().tap_to_click })}
                                />
                                <Chip
                                    label={look((s) => (s.accel_profile === "flat" ? "Speed: flat" : "Speed: adaptive"))}
                                    on={look((s) => s.accel_profile === "adaptive")}
                                    onClicked={() =>
                                        commit({ accel_profile: look.peek().accel_profile === "flat" ? "adaptive" : "flat" })
                                    }
                                />
                            </box>
                            <SliderRow
                                name="Pointer"
                                min={-1}
                                max={1}
                                step={0.05}
                                value={look((s) => s.sensitivity)}
                                text={look((s) => s.sensitivity.toFixed(2))}
                                onChange={(value) => commit({ sensitivity: Math.round(value * 20) / 20 })}
                            />
                            <SliderRow
                                name="Repeat"
                                min={10}
                                max={60}
                                step={1}
                                value={look((s) => s.repeat_rate)}
                                text={look((s) => String(s.repeat_rate))}
                                onChange={(value) => commit({ repeat_rate: Math.round(value) })}
                            />
                            <SliderRow
                                name="Delay"
                                min={150}
                                max={700}
                                step={10}
                                value={look((s) => s.repeat_delay)}
                                text={look((s) => String(s.repeat_delay))}
                                onChange={(value) => commit({ repeat_delay: Math.round(value / 10) * 10 })}
                            />
                            <SliderRow
                                name="Scroll"
                                min={0.1}
                                max={1}
                                step={0.05}
                                value={look((s) => s.scroll_factor)}
                                text={look((s) => s.scroll_factor.toFixed(2))}
                                onChange={(value) => commit({ scroll_factor: Math.round(value * 20) / 20 })}
                            />
                        </box>

                        <box visible={section((id) => id === "notifications")} orientation={Gtk.Orientation.VERTICAL} spacing={12}>
                            <label cssClasses={["set-title"]} halign={Gtk.Align.START} label="Notifications" />
                            <box cssClasses={["set-row"]} spacing={10}>
                                <box orientation={Gtk.Orientation.VERTICAL} hexpand>
                                    <label cssClasses={["set-name"]} halign={Gtk.Align.START} label="Do not disturb" />
                                    <label
                                        cssClasses={["set-note"]}
                                        halign={Gtk.Align.START}
                                        label="New toasts stay hidden until this is off."
                                    />
                                </box>
                                <Chip
                                    label={system((item) => (item.dnd ? "On" : "Off"))}
                                    on={system((item) => item.dnd)}
                                    onClicked={() => {
                                        setSystem({ ...system.peek(), dnd: !system.peek().dnd })
                                        systemCmd(["dnd", "toggle"]).then(() => refreshSystem())
                                    }}
                                />
                            </box>
                            <Chip
                                label="Notification history"
                                on={false}
                                onClicked={() => run(`${SCRIPTS}/toggle.sh notifications`)}
                            />
                            <label
                                cssClasses={["set-note"]}
                                halign={Gtk.Align.START}
                                label="Super+Shift+N opens the same history."
                            />
                        </box>

                        <box visible={section((id) => id === "keybinds")} orientation={Gtk.Orientation.VERTICAL} spacing={8}>
                            <label cssClasses={["set-title"]} halign={Gtk.Align.START} label="Keybinds" />
                            <label
                                cssClasses={["set-note"]}
                                halign={Gtk.Align.START}
                                label="Volume, brightness, and media keys stay on the laptop row."
                            />
                            {BIND_GROUPS.map(([group, binds]) => (
                                <box orientation={Gtk.Orientation.VERTICAL} spacing={6}>
                                    <label cssClasses={["set-head"]} halign={Gtk.Align.START} label={group} />
                                    {binds.map(([keys, action]) => (
                                        <box cssClasses={["set-row"]} spacing={12}>
                                            <label cssClasses={["settings-key"]} label={keys} />
                                            <label cssClasses={["set-note"]} hexpand halign={Gtk.Align.START} label={action} />
                                        </box>
                                    ))}
                                </box>
                            ))}
                        </box>

                        <box visible={section((id) => id === "about")} orientation={Gtk.Orientation.VERTICAL} spacing={8}>
                            <label cssClasses={["set-title"]} halign={Gtk.Align.START} label="About" />
                            <Fact name="Time" value={system((item) => item.now || "—")} />
                            <Fact name="Timezone" value={system((item) => item.timezone || "—")} />
                            <box cssClasses={["set-row"]} spacing={10}>
                                <label cssClasses={["settings-key"]} label="Network time" />
                                <label
                                    cssClasses={["set-note"]}
                                    hexpand
                                    halign={Gtk.Align.START}
                                    label={system((item) => (item.ntp ? "On" : "Off"))}
                                />
                                <Chip
                                    label={system((item) => (item.ntp ? "On" : "Off"))}
                                    on={system((item) => item.ntp)}
                                    onClicked={() => systemCmd(["ntp", "toggle"]).then(() => refreshSystem())}
                                />
                            </box>
                            <Fact name="Name" value={system((item) => item.host || "—")} />
                            <Fact name="User" value={system((item) => item.user || "—")} />
                            <Fact name="System" value={system((item) => item.os || "—")} />
                            <Fact name="Kernel" value={system((item) => item.kernel || "—")} />
                            <Fact name="Desktop" value={system((item) => item.desktop || "—")} />
                            <Fact name="Processor" value={system((item) => item.cpu || "—")} />
                            <Fact name="Memory" value={system((item) => item.mem || "—")} />
                            <Fact name="Disk" value={system((item) => `${item.disk} on home`)} />
                            <Fact name="Uptime" value={system((item) => item.uptime || "—")} />
                        </box>
                    </box>
                </scrolledwindow>
            </box>
        </window>
    )
}
