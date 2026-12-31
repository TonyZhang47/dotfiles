import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Desktop counterpart of MangoHud. Super+Alt+Z toggles it outside games.
PanelWindow {
    id: root
    readonly property var colors: ({ gpu: "#3fb37a", vram: "#b46ee0", cpu: "#3aa0e0", ram: "#d0608c", batt: "#f0a040" })
    readonly property color alert: "#ff5c5c"

    property int span: 220

    // Where the user dropped the box. The drawn spot is kept on screen.
    property real savedX: 14
    property real savedY: 14

    function clampX(v) { return Math.round(Math.max(0, Math.min(v, root.width - box.width))) }
    function clampY(v) { return Math.round(Math.max(0, Math.min(v, root.height - box.height))) }

    function loadSpot() {
        try {
            const spot = JSON.parse(spotFile.text())
            if (isFinite(spot.x) && isFinite(spot.y)) {
                root.savedX = spot.x
                root.savedY = spot.y
            }
        } catch (err) {}
    }

    function saveSpot() {
        root.savedX = box.x
        root.savedY = box.y
        spotFile.setText(JSON.stringify({ x: root.savedX, y: root.savedY }) + "\n")
    }

    // Full-screen and see-through, so dragging is smooth. Only the box takes the mouse.
    visible: ShellState.stats && statRows.count > 0
    focusable: false
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    mask: Region { item: box }
    WlrLayershell.namespace: "qs-stats"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    FileView {
        id: spotFile
        path: Theme.home + "/.local/state/rice/stats-overlay.json"
        printErrors: false
        blockLoading: true
        onLoaded: root.loadSpot()
        Component.onCompleted: if (loaded) root.loadSpot()
    }

    ListModel { id: statRows }

    function show(rows) {
        root.span = rows.some(r => r.c) ? 276 : 220
        while (statRows.count > rows.length)
            statRows.remove(statRows.count - 1)
        for (let i = 0; i < rows.length; i++) {
            if (i < statRows.count)
                statRows.set(i, rows[i])
            else
                statRows.append(rows[i])
        }
    }

    Process {
        command: ["python3", Theme.scripts + "/stats-overlay.py"]
        running: ShellState.stats
        onRunningChanged: if (!running) statRows.clear()
        stdout: SplitParser {
            onRead: data => {
                let rows
                try { rows = JSON.parse(data) } catch (err) { return }
                root.show(rows)
            }
        }
    }

    component Cell: Text {
        color: "#f2f2f2"
        font.family: Theme.font
        font.pixelSize: 16
        font.bold: true
        horizontalAlignment: Text.AlignRight
        anchors.verticalCenter: parent.verticalCenter
    }

    Rectangle {
        id: box
        x: root.clampX(root.savedX)
        y: root.clampY(root.savedY)
        width: root.span + 24
        height: list.height + 20
        radius: 10
        color: Qt.rgba(0.05, 0.05, 0.05, 0.78)

        MouseArea {
            id: grip
            anchors.fill: parent
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property real grabX: 0
            property real grabY: 0
            property bool moved: false
            onPressed: mouse => {
                grabX = mouse.x
                grabY = mouse.y
                moved = false
            }
            onPositionChanged: mouse => {
                if (!pressed)
                    return
                const at = mapToItem(box.parent, mouse.x, mouse.y)
                root.savedX = root.clampX(at.x - grabX)
                root.savedY = root.clampY(at.y - grabY)
                moved = true
            }
            onReleased: if (moved) root.saveSpot()
            onCanceled: if (moved) root.saveSpot()
            onDoubleClicked: {
                root.savedX = 14
                root.savedY = 14
                moved = false
                root.saveSpot()
            }
        }

        Column {
            id: list
            x: 12
            y: 10
            width: parent.width - 24

            Repeater {
                model: statRows
                Item {
                    id: line
                    required property string label
                    required property string kind
                    required property string a
                    required property string b
                    required property string c
                    required property string wide
                    required property bool warn
                    required property bool hot
                    readonly property color ink: warn ? root.alert : "#f2f2f2"
                    width: list.width
                    height: 24

                    Cell {
                        x: 0
                        text: line.label
                        color: root.colors[line.kind] || "#f2f2f2"
                    }
                    Cell { x: 70; width: 64; text: line.a; color: line.ink }
                    Cell { x: 134; width: 86; text: line.b; color: line.hot ? root.alert : line.ink }
                    Cell { x: 220; width: 56; text: line.c; color: line.ink }
                    Cell { anchors.right: parent.right; text: line.wide; color: line.ink }
                }
            }
        }
    }
}
