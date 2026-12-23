import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "components"

PanelWindow {
    id: root
    visible: ShellState.open === "vpn"
    focusable: true
    exclusiveZone: 0
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.namespace: "quickshell"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    Item {
        id: keys
        focus: true
        Keys.onEscapePressed: {
            if (query) { query = ""; sel = 0; return }
            if (mode === "import") { mode = "servers"; sel = 0; return }
            ShellState.hidePanels()
        }
        Keys.onUpPressed: {
            const list = rows()
            if (!list.length) return
            sel = (sel - 1 + list.length) % list.length
            point(list[sel])
        }
        Keys.onDownPressed: {
            const list = rows()
            if (!list.length) return
            sel = (sel + 1) % list.length
            point(list[sel])
        }
        Keys.onReturnPressed: act(rows()[sel])
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Backspace) {
                query = query.slice(0, -1)
                sel = 0
                return
            }
            if (event.text && event.text >= " " && !event.modifiers)
                {
                    query += event.text
                    sel = 0
                }
        }
    }

    property var feed: ({ connections: [], files: [] })
    property string query: ""
    property int sel: 0
    property string mode: "servers"
    property string status: ""
    property real aimLat: 28
    property real aimLon: -20
    property bool aimOn: false

    readonly property var cities: [
        [40.7, -74], [34, -118], [41.9, -87.6], [49.2, -123], [19.4, -99.1],
        [51.5, -0.1], [48.9, 2.3], [52.5, 13.4], [52.4, 4.9], [41.9, 12.5],
        [59.3, 18.1], [55.7, 12.6], [35.7, 139.7], [37.6, 127], [1.3, 103.8],
        [22.3, 114.2], [-33.9, 151.2], [-37.8, 145], [-23.5, -46.6], [-26.2, 28],
        [25.2, 55.3], [19.1, 72.9], [31.2, 121.5], [13.8, 100.5], [30, 31.2],
        [64.1, -21.9], [59.9, 10.8], [50.1, 14.4], [47.4, 19.1], [37.9, 23.7]
    ]

    function rows() {
        const q = query.trim().toLowerCase()
        const source = mode === "import" ? (feed.files || []) : (feed.connections || [])
        return source.filter(item => !q || ((item.name || "") + " " + (item.country || "") + " " + (item.code || "")).toLowerCase().includes(q))
    }

    function point(item) {
        if (!item)
            return
        aimLat = item.lat || 28
        aimLon = item.lon || -20
        aimOn = !!item.active
        globe.requestPaint()
    }

    function refresh() {
        listProc.running = true
    }

    function act(item) {
        if (!item)
            return
        if (item.path) {
            status = "Importing…"
            importProc.command = ["python3", Theme.scripts + "/vpn.py", "import", item.path]
            importProc.running = true
            return
        }
        status = item.active ? "Disconnecting…" : "Connecting…"
        connProc.command = ["python3", Theme.scripts + "/vpn.py", item.active ? "down" : "up", item.name]
        connProc.running = true
    }

    function project(lat, lon, lat0, lon0) {
        const φ = lat * Math.PI / 180
        const λ = lon * Math.PI / 180
        const φ0 = lat0 * Math.PI / 180
        const λ0 = lon0 * Math.PI / 180
        const front = Math.sin(φ0) * Math.sin(φ) + Math.cos(φ0) * Math.cos(φ) * Math.cos(λ - λ0)
        if (front < 0.05)
            return null
        return {
            x: Math.cos(φ) * Math.sin(λ - λ0),
            y: Math.cos(φ0) * Math.sin(φ) - Math.sin(φ0) * Math.cos(φ) * Math.cos(λ - λ0)
        }
    }

    onVisibleChanged: {
        if (!visible)
            return
        query = ""
        sel = 0
        mode = "servers"
        status = ""
        refresh()
        keys.forceActiveFocus()
    }


    Process {
        id: listProc
        command: ["python3", Theme.scripts + "/vpn.py", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.feed = JSON.parse(text)
                    const list = root.rows()
                    root.point(list[Math.min(root.sel, Math.max(list.length - 1, 0))] || (root.feed.connections || []).find(item => item.active))
                } catch (err) {}
            }
        }
    }
    Process {
        id: importProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text)
                    root.status = result.ok ? "Connected" : (result.error || "Could not import")
                } catch (err) { root.status = "Could not import" }
                root.mode = "servers"
                root.query = ""
                root.refresh()
            }
        }
    }
    Process {
        id: connProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text)
                    root.status = result.ok ? (root.status.indexOf("Disc") === 0 ? "Disconnected" : "Connected") : (result.error || "Could not connect")
                } catch (err) { root.status = "Could not connect" }
                root.refresh()
            }
        }
    }
    Timer {
        interval: 2000
        running: root.visible
        repeat: true
        onTriggered: root.refresh()
    }

    MouseArea { anchors.fill: parent; onClicked: ShellState.hidePanels() }

    Rectangle {
        width: 900
        height: 560
        radius: 22
        color: Theme.background
        border.color: Theme.color2
        anchors.centerIn: parent
        MouseArea { anchors.fill: parent }

        Row {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 8

            Canvas {
                id: globe
                width: 340
                height: parent.height
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    const cx = width / 2
                    const cy = height / 2 + 6
                    const radius = Math.min(width, height) * 0.38
                    ctx.fillStyle = Theme.color1
                    ctx.beginPath()
                    ctx.arc(cx, cy, radius, 0, Math.PI * 2)
                    ctx.fill()
                    ctx.strokeStyle = Theme.color2
                    ctx.lineWidth = 1.5
                    ctx.stroke()
                    ctx.lineWidth = 1
                    function ring(pts) {
                        let started = false
                        ctx.beginPath()
                        for (let i = 0; i < pts.length; i++) {
                            const pt = pts[i]
                            if (!pt) { started = false; continue }
                            const x = cx + pt.x * radius
                            const y = cy - pt.y * radius
                            if (!started) { ctx.moveTo(x, y); started = true }
                            else ctx.lineTo(x, y)
                        }
                        ctx.stroke()
                    }
                    for (const lat of [-60, -30, 0, 30, 60]) {
                        const pts = []
                        for (let lon = -180; lon <= 180; lon += 6)
                            pts.push(root.project(lat, lon, root.aimLat, root.aimLon))
                        ring(pts)
                    }
                    for (const lon of [-120, -60, 0, 60, 120]) {
                        const pts = []
                        for (let lat = -80; lat <= 80; lat += 4)
                            pts.push(root.project(lat, lon, root.aimLat, root.aimLon))
                        ring(pts)
                    }
                    ctx.fillStyle = Theme.color7
                    for (const city of root.cities) {
                        const pt = root.project(city[0], city[1], root.aimLat, root.aimLon)
                        if (!pt) continue
                        ctx.beginPath()
                        ctx.arc(cx + pt.x * radius, cy - pt.y * radius, 2.2, 0, Math.PI * 2)
                        ctx.fill()
                    }
                    const here = root.project(root.aimLat, root.aimLon, root.aimLat, root.aimLon)
                    if (!here) return
                    const x = cx + here.x * radius
                    const y = cy - here.y * radius
                    ctx.strokeStyle = Theme.color6
                    ctx.fillStyle = Theme.color6
                    ctx.lineWidth = 2
                    ctx.beginPath()
                    ctx.arc(x, y, root.aimOn ? 9 : 6, 0, Math.PI * 2)
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.arc(x, y, 3, 0, Math.PI * 2)
                    ctx.fill()
                }
            }

            Column {
                width: parent.width - 348
                height: parent.height
                spacing: 10

                Row {
                    width: parent.width
                    Column {
                        width: parent.width - 90
                        Text { text: "VPN"; color: Theme.color7; font.family: Theme.font; font.bold: true; font.pixelSize: 22 }
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: {
                                if (root.status) return root.status
                                if (root.mode === "import") return "Choose a config"
                                const live = (root.feed.connections || []).find(item => item.active)
                                if (live) return "Connected · " + (live.country || live.name)
                                if ((root.feed.connections || []).length) return (root.feed.connections || []).length + " servers"
                                return "No servers yet"
                            }
                            color: Theme.color5
                            font.family: Theme.font
                            font.pixelSize: 12
                        }
                    }
                    Chip {
                        label: root.mode === "import" ? "Back" : "Import"
                        onClicked: {
                            root.mode = root.mode === "import" ? "servers" : "import"
                            root.query = ""
                            root.sel = 0
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 36
                    radius: 12
                    color: Theme.mix(Theme.background, Theme.color1, 70)
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        text: root.query || "Search countries"
                        color: root.query ? Theme.color7 : Theme.color5
                        font.family: Theme.font
                        font.pixelSize: 13
                    }
                }

                ListView {
                    width: parent.width
                    height: parent.height - 120
                    clip: true
                    model: root.rows()
                    spacing: 4
                    delegate: Rectangle {
                        width: ListView.view.width
                        height: 52
                        radius: 12
                        color: index === root.sel ? Theme.color2 : "transparent"
                        Row {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 10
                            Text {
                                width: 28
                                text: modelData.code || "•"
                                color: Theme.color6
                                font.family: Theme.font
                                font.pixelSize: 13
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Column {
                                width: parent.width - 80
                                anchors.verticalCenter: parent.verticalCenter
                                Text {
                                    width: parent.width
                                    text: modelData.country || modelData.name
                                    elide: Text.ElideRight
                                    color: Theme.color7
                                    font.family: Theme.font
                                    font.pixelSize: 14
                                }
                                Text {
                                    width: parent.width
                                    text: modelData.folder ? (modelData.name + " · " + modelData.folder) : (modelData.country ? modelData.name : "No country in the name")
                                    elide: Text.ElideRight
                                    color: Theme.color5
                                    font.family: Theme.font
                                    font.pixelSize: 12
                                }
                            }
                            Text {
                                visible: !!modelData.active
                                text: "On"
                                color: Theme.color6
                                font.family: Theme.font
                                font.pixelSize: 12
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                root.sel = index
                                root.point(modelData)
                                root.act(modelData)
                            }
                        }
                    }
                    Text {
                        visible: root.rows().length === 0
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: root.mode === "import" ? "No WireGuard file in Downloads, Documents, or Desktop." : "Import a .conf to add a server."
                        color: Theme.color5
                        font.family: Theme.font
                        font.pixelSize: 12
                    }
                }
            }
        }
    }
}
