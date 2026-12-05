import { Astal, Gdk, Gtk } from "ags/gtk4"
import GLib from "gi://GLib?version=2.0"
import { With } from "ags"
import app from "ags/gtk4/app"
import { SCRIPTS, jsonPoll, run } from "../lib"

type Action = { id: string; label: string }

type Note = {
    id: number | string
    kind: "active" | "history"
    app: string
    summary: string
    body: string
    icon: string
    urgency: "low" | "normal" | "high"
    actions: Action[]
    restore?: boolean
}

type Feed = { dnd: boolean; notes: Note[] }

const EMPTY: Feed = { dnd: false, notes: [] }

function dismiss(note: Note) {
    run(["makoctl", "dismiss", "-n", String(note.id)])
}

function invoke(note: Note, action: Action) {
    run(["makoctl", "invoke", "-n", String(note.id), action.id])
}

function NoteCard(note: Note) {
    const classes = ["note-row"]
    if (note.urgency === "high") classes.push("note-row-high")
    if (note.urgency === "low") classes.push("note-row-low")
    const controls =
        note.kind === "active" || note.restore ? (
            <box spacing={6}>
                {note.actions.map((action) => (
                    <button cssClasses={["note-chip"]} onClicked={() => invoke(note, action)}>
                        <label label={action.label} />
                    </button>
                ))}
                {note.kind === "active" ? (
                    <button cssClasses={["note-chip"]} onClicked={() => dismiss(note)}>
                        <label label="Dismiss" />
                    </button>
                ) : (
                    <button cssClasses={["note-chip"]} onClicked={() => run(["makoctl", "restore"])}>
                        <label label="Restore" />
                    </button>
                )}
            </box>
        ) : null
    return (
        <box cssClasses={classes} spacing={10}>
            {note.icon ? (
                <image cssClasses={["note-icon"]} iconName={note.icon} pixelSize={22} />
            ) : (
                <label cssClasses={["note-glyph"]} label="󰂚" />
            )}
            <box orientation={Gtk.Orientation.VERTICAL} hexpand spacing={1}>
                <box spacing={8}>
                    <label cssClasses={["note-app"]} hexpand halign={Gtk.Align.START} ellipsize={3} label={note.app} />
                    {controls}
                </box>
                {note.summary.toLowerCase() !== note.app.toLowerCase() ? (
                    <label
                        cssClasses={["note-summary"]}
                        halign={Gtk.Align.START}
                        xalign={0}
                        wrap
                        lines={2}
                        ellipsize={3}
                        label={note.summary}
                    />
                ) : null}
                {note.body && note.body !== note.summary ? (
                    <label
                        cssClasses={[
                            note.summary.toLowerCase() === note.app.toLowerCase() ? "note-summary" : "note-body",
                        ]}
                        halign={Gtk.Align.START}
                        xalign={0}
                        wrap
                        lines={2}
                        ellipsize={3}
                        label={note.body}
                    />
                ) : null}
            </box>
        </box>
    )
}

function Notes({ list }: { list: Note[] }) {
    const active = list.filter((note) => note.kind === "active")
    const history = list.filter((note) => note.kind === "history")
    if (list.length === 0) {
        return (
            <box cssClasses={["note-empty"]} orientation={Gtk.Orientation.VERTICAL} spacing={6}>
                <label cssClasses={["note-glyph"]} halign={Gtk.Align.CENTER} label="󰂚" />
                <label cssClasses={["set-note"]} halign={Gtk.Align.CENTER} label="Nothing waiting" />
            </box>
        )
    }
    return (
        <box orientation={Gtk.Orientation.VERTICAL} spacing={8}>
            {active.length > 0 ? (
                <label cssClasses={["set-head"]} halign={Gtk.Align.START} label="Now" />
            ) : null}
            {active.map((note) => NoteCard(note))}
            {history.length > 0 ? (
                <label cssClasses={["set-head"]} halign={Gtk.Align.START} label="Earlier" />
            ) : null}
            {history.map((note) => NoteCard(note))}
        </box>
    )
}

export function Notifications() {
    const feed = jsonPoll<Feed>(EMPTY, 1500, `python3 "${SCRIPTS}/notifications.py"`)
    const mon = app.get_monitors()[0]
    const listHeight = Math.min(560, Math.round((mon?.get_geometry().height ?? 1000) * 0.62))

    return (
        <window
            name="notifications"
            namespace="ags"
            application={app}
            visible={false}
            exclusivity={Astal.Exclusivity.IGNORE}
            layer={Astal.Layer.OVERLAY}
            keymode={Astal.Keymode.EXCLUSIVE}
            anchor={Astal.WindowAnchor.TOP | Astal.WindowAnchor.RIGHT}
            marginTop={12}
            marginRight={12}
            widthRequest={400}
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
        >
            <box cssClasses={["window", "notes"]} orientation={Gtk.Orientation.VERTICAL} spacing={10}>
                <With value={feed}>
                    {(data) => {
                        const showing = data.notes.filter((note) => note.kind === "active").length
                        const status = data.dnd
                            ? "Muted"
                            : showing > 0
                              ? `${showing} showing`
                              : data.notes.length > 0
                                ? `${data.notes.length} earlier`
                                : "Clear"
                        return (
                            <box orientation={Gtk.Orientation.VERTICAL} spacing={10}>
                                <box spacing={8}>
                                    <box orientation={Gtk.Orientation.VERTICAL} hexpand>
                                        <label
                                            cssClasses={["set-title"]}
                                            halign={Gtk.Align.START}
                                            label="Notifications"
                                        />
                                        <label cssClasses={["set-note"]} halign={Gtk.Align.START} label={status} />
                                    </box>
                                    <button
                                        cssClasses={data.dnd ? ["set-chip", "set-chip-on"] : ["set-chip"]}
                                        onClicked={() => run(["makoctl", "mode", "-t", "do-not-disturb"])}
                                    >
                                        <label label={data.dnd ? "Muted" : "Mute"} />
                                    </button>
                                    {showing > 0 ? (
                                        <button
                                            cssClasses={["set-chip"]}
                                            onClicked={() => run(["makoctl", "dismiss", "--all"])}
                                        >
                                            <label label="Dismiss" />
                                        </button>
                                    ) : null}
                                </box>
                                <scrolledwindow
                                    hexpand
                                    hscrollbarPolicy={Gtk.PolicyType.NEVER}
                                    $={(sw) => {
                                        const fit = () => {
                                            sw.propagate_natural_height = true
                                            sw.max_content_height = listHeight
                                            const child = sw.get_child()
                                            if (!child) return
                                            const nat = child.measure(Gtk.Orientation.VERTICAL, 368)[1]
                                            if (nat > 0) sw.min_content_height = Math.min(nat, listHeight)
                                        }
                                        GLib.idle_add(GLib.PRIORITY_DEFAULT, () => {
                                            fit()
                                            return GLib.SOURCE_REMOVE
                                        })
                                    }}
                                >
                                    <Notes list={data.notes} />
                                </scrolledwindow>
                            </box>
                        )
                    }}
                </With>
            </box>
        </window>
    )
}
