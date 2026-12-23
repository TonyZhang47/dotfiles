import QtQuick
import Quickshell
import Quickshell.Wayland
import "components"

PanelWindow {
    id: root
    visible: ShellState.open === "notifications"
    focusable: true
    exclusiveZone: 0
    color: "transparent"
    implicitWidth: 400
    implicitHeight: Math.min(560, box.implicitHeight + 16)
    anchors.top: true
    anchors.right: true
    margins.top: 12
    margins.right: 12
    WlrLayershell.namespace: "quickshell"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    Item {
        id: keys
        focus: true
        Keys.onEscapePressed: ShellState.hidePanels()
    }

    onVisibleChanged: if (visible) {
        keys.forceActiveFocus()
        Sys.refreshNotes()
    }

    readonly property var activeNotes: (Sys.notes.notes || []).filter(n => n.kind === "active")
    readonly property var historyNotes: (Sys.notes.notes || []).filter(n => n.kind === "history")
    readonly property string statusText: {
        if (Sys.notes.dnd)
            return "Muted"
        if (activeNotes.length)
            return activeNotes.length + " showing"
        if ((Sys.notes.notes || []).length)
            return (Sys.notes.notes || []).length + " earlier"
        return "Clear"
    }

    Rectangle {
        id: box
        width: 400
        radius: 18
        color: Theme.background
        implicitHeight: col.implicitHeight + 32

        Column {
            id: col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 16
            spacing: 10

            Row {
                width: parent.width
                spacing: 8
                Column {
                    width: parent.width - 150
                    Text {
                        text: "Notifications"
                        color: Theme.color7
                        font.family: Theme.font
                        font.bold: true
                        font.pixelSize: 22
                    }
                    Text {
                        text: root.statusText
                        color: Theme.color5
                        font.family: Theme.font
                        font.pixelSize: 12
                    }
                }
                Chip {
                    label: Sys.notes.dnd ? "Muted" : "Mute"
                    on: Sys.notes.dnd
                    onClicked: ShellState.run(["makoctl", "mode", "-t", "do-not-disturb"])
                }
                Chip {
                    visible: root.activeNotes.length > 0
                    label: "Dismiss"
                    onClicked: ShellState.run(["makoctl", "dismiss", "--all"])
                }
            }

            Column {
                width: parent.width
                spacing: 8
                visible: (Sys.notes.notes || []).length === 0
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "󰂚"
                    color: Theme.color6
                    font.family: Theme.font
                    font.pixelSize: 20
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Nothing waiting"
                    color: Theme.color5
                    font.family: Theme.font
                    font.pixelSize: 12
                }
            }

            Text {
                visible: root.activeNotes.length > 0
                text: "Now"
                color: Theme.color6
                font.family: Theme.font
                font.pixelSize: 11
            }
            Repeater {
                model: root.activeNotes
                delegate: noteCard
            }
            Text {
                visible: root.historyNotes.length > 0
                text: "Earlier"
                color: Theme.color6
                font.family: Theme.font
                font.pixelSize: 11
            }
            Repeater {
                model: root.historyNotes
                delegate: noteCard
            }
        }
    }

    Component {
        id: noteCard
        Rectangle {
            id: noteCardRoot
            property var noteId: modelData.id
            width: 368
            radius: 12
            color: Theme.mix(Theme.background, Theme.color1, 90)
            implicitHeight: inner.implicitHeight + 20
            opacity: modelData.urgency === "low" ? 0.72 : 1

            Rectangle {
                visible: modelData.urgency === "high"
                width: 3
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                color: Theme.color6
            }

            Column {
                id: inner
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 10
                spacing: 2
                Row {
                    width: parent.width
                    Text {
                        width: parent.width
                        text: modelData.app
                        elide: Text.ElideRight
                        color: Theme.color6
                        font.family: Theme.font
                        font.pixelSize: 12
                    }
                }
                Text {
                    width: parent.width
                    visible: modelData.summary && modelData.summary.toLowerCase() !== modelData.app.toLowerCase()
                    text: modelData.summary
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    color: Theme.color7
                    font.family: Theme.font
                    font.bold: true
                    font.pixelSize: 14
                }
                Text {
                    width: parent.width
                    visible: modelData.body && modelData.body !== modelData.summary
                    text: modelData.body
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    color: Theme.color5
                    font.family: Theme.font
                    font.pixelSize: 12
                }
                Row {
                    spacing: 6
                    visible: modelData.kind === "active" || modelData.restore
                    Repeater {
                        model: modelData.actions || []
                        Chip {
                            label: modelData.label
                            onClicked: ShellState.run(["makoctl", "invoke", "-n", String(noteCardRoot.noteId), modelData.id])
                        }
                    }
                    Chip {
                        visible: modelData.kind === "active"
                        label: "Dismiss"
                        onClicked: ShellState.run(["makoctl", "dismiss", "-n", String(modelData.id)])
                    }
                    Chip {
                        visible: modelData.kind !== "active" && modelData.restore
                        label: "Restore"
                        onClicked: ShellState.run(["makoctl", "restore"])
                    }
                }
            }
        }
    }
}
