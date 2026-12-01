import { Astal, Gdk, Gtk } from "ags/gtk4"
import { With } from "ags"
import app from "ags/gtk4/app"
import { SCRIPTS, jsonPoll, run } from "../lib"

type Note = {
    id: number | string
    kind: "active" | "history"
    app: string
    summary: string
    body: string
    restore?: boolean
}

function act(note: Note) {
    if (note.kind === "active") {
        run(["makoctl", "dismiss", "-n", String(note.id)])
        return
    }
    if (note.restore) run(["makoctl", "restore"])
}

export function Notifications() {
    const notes = jsonPoll<Note[]>([], 1500, `python3 "${SCRIPTS}/notifications.py"`)
    const mon = app.get_monitors()[0]
    const height = Math.round((mon?.get_geometry().height ?? 1000) * 0.7)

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
            widthRequest={420}
            heightRequest={height}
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
            <box cssClasses={["window", "notes"]} orientation={Gtk.Orientation.VERTICAL} spacing={8}>
                <box spacing={8}>
                    <label cssClasses={["set-title"]} hexpand halign={Gtk.Align.START} label="Notifications" />
                    <button cssClasses={["set-chip"]} onClicked={() => run(["makoctl", "dismiss", "--all"])}>
                        <label label="Dismiss" />
                    </button>
                </box>
                <scrolledwindow hexpand vexpand>
                    <With value={notes}>
                        {(list) =>
                            list.length === 0 ? (
                                <label
                                    cssClasses={["set-note"]}
                                    halign={Gtk.Align.START}
                                    label="Nothing yet"
                                />
                            ) : (
                                <box orientation={Gtk.Orientation.VERTICAL} spacing={6}>
                                    {list.map((note) => (
                                        <button
                                            cssClasses={["note-row"]}
                                            onClicked={() => act(note)}
                                        >
                                            <box orientation={Gtk.Orientation.VERTICAL} spacing={2}>
                                                <box spacing={8}>
                                                    <label
                                                        cssClasses={["note-app"]}
                                                        halign={Gtk.Align.START}
                                                        ellipsize={3}
                                                        label={note.app}
                                                    />
                                                    <label
                                                        cssClasses={["note-kind"]}
                                                        hexpand
                                                        halign={Gtk.Align.END}
                                                        label={
                                                            note.kind === "active"
                                                                ? "showing"
                                                                : note.restore
                                                                  ? "restore"
                                                                  : "earlier"
                                                        }
                                                    />
                                                </box>
                                                <label
                                                    cssClasses={["note-summary"]}
                                                    halign={Gtk.Align.START}
                                                    xalign={0}
                                                    wrap
                                                    label={note.summary}
                                                />
                                                {note.body ? (
                                                    <label
                                                        cssClasses={["note-body"]}
                                                        halign={Gtk.Align.START}
                                                        xalign={0}
                                                        wrap
                                                        label={note.body}
                                                    />
                                                ) : null}
                                            </box>
                                        </button>
                                    ))}
                                </box>
                            )
                        }
                    </With>
                </scrolledwindow>
            </box>
        </window>
    )
}
