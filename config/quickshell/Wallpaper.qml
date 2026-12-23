import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: root
    visible: ShellState.open === "wallpaper"
    focusable: true
    exclusiveZone: 0
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.namespace: "qs-wallpaper"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    Item {
        id: keys
        focus: true
        Keys.onEscapePressed: ShellState.hidePanels()
        Keys.onLeftPressed: step(-1)
        Keys.onRightPressed: step(1)
        Keys.onUpPressed: switchCollection(-1)
        Keys.onDownPressed: switchCollection(1)
        Keys.onReturnPressed: confirm()
        Keys.onPressed: event => {
            if (event.key === Qt.Key_W)
                switchCollection(-1)
            if (event.key === Qt.Key_S)
                switchCollection(1)
        }
    }

    property var collections: []
    property var library: []
    property int collection: 0
    property int index: 0
    property real visualCenter: 0
    property string current: ""
    property string busy: ""
    property string lastCollection: ""
    property string lastFile: ""
    property var items: []
    property var selected: null
    property string collectionName: ""
    property bool slideCards: false

    function syncItems() {
        const entry = collections[collection]
        items = (entry && entry.items) ? entry.items : []
        collectionName = (entry && entry.name) ? entry.name : ""
        selected = items.length ? items[wrap(index, items.length)] : null
    }

    function wrap(value, count) {
        if (count <= 0) return 0
        return ((value % count) + count) % count
    }

    function sameLibrary(next) {
        if (library.length !== next.length)
            return false
        for (let i = 0; i < next.length; i++) {
            if (library[i].file !== next[i].file || library[i].thumb !== next[i].thumb)
                return false
        }
        return true
    }

    function restoreFocus() {
        let nextCollection = collections.findIndex(entry => entry.id === lastCollection)
        const wantedFile = lastFile || current
        if (nextCollection < 0 && wantedFile) {
            nextCollection = collections.findIndex(entry => (entry.items || []).some(item => item.file === wantedFile))
        }
        if (nextCollection < 0)
            nextCollection = 0
        const nextItems = (collections[nextCollection] && collections[nextCollection].items) || []
        let nextIndex = nextItems.findIndex(item => item.file === wantedFile)
        if (nextIndex < 0)
            nextIndex = 0
        collection = nextCollection
        index = nextIndex
        visualCenter = nextIndex
        syncItems()
    }

    function reload() {
        libProc.command = ["python3", Theme.scripts + "/wallpaper-lib.py", "list"]
        libProc.running = true
    }

    Component.onCompleted: reload()

    function persist() {
        if (saveProc.running)
            return
        saveProc.command = ["python3", Theme.scripts + "/wallpaper-lib.py", "save", JSON.stringify({
            lastCollection: root.lastCollection,
            lastFile: root.lastFile
        })]
        saveProc.running = true
    }

    function step(by) {
        if (items.length < 2 || busy)
            return
        index = wrap(index + by, items.length)
        visualCenter += by
        syncItems()
    }

    function switchCollection(by) {
        if (collections.length < 2)
            return
        slideCards = false
        collection = Math.max(0, Math.min(collections.length - 1, collection + by))
        syncItems()
        const applied = items.findIndex(item => item.file === current)
        index = applied >= 0 ? applied : 0
        visualCenter = index
        syncItems()
        Qt.callLater(() => slideCards = true)
    }

    function confirm() {
        if (!selected || busy)
            return
        current = selected.file
        busy = "Applying wallpaper…"
        ShellState.script("change-wallpaper.sh", [selected.file])
        closeTimer.start()
    }

    onVisibleChanged: {
        if (visible) {
            slideCards = false
            if (library.length)
                restoreFocus()
            reload()
            keys.forceActiveFocus()
            Qt.callLater(() => slideCards = true)
            return
        }
        lastCollection = (collections[collection] && collections[collection].id) || ""
        lastFile = selected ? selected.file : ""
        persist()
        busy = ""
    }

    Process {
        id: libProc
        command: ["python3", Theme.scripts + "/wallpaper-lib.py", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text)
                    const nextLibrary = data.library || []
                    if (!root.sameLibrary(nextLibrary))
                        root.library = nextLibrary
                    root.collections = data.collections || []
                    root.current = data.current || ""
                    root.lastCollection = data.lastCollection || ""
                    root.lastFile = data.lastFile || ""
                    root.slideCards = false
                    if (root.visible) {
                        const keepId = (root.collections[root.collection] && root.collections[root.collection].id) || root.lastCollection
                        const keepFile = root.selected ? root.selected.file : root.lastFile
                        let nextCollection = root.collections.findIndex(entry => entry.id === keepId)
                        if (nextCollection < 0)
                            nextCollection = data.collection || 0
                        const nextItems = (root.collections[nextCollection] && root.collections[nextCollection].items) || []
                        let nextIndex = nextItems.findIndex(item => item.file === keepFile)
                        if (nextIndex < 0)
                            nextIndex = data.index || 0
                        root.collection = nextCollection
                        root.index = nextIndex
                        root.visualCenter = nextIndex
                    } else {
                        root.collection = data.collection || 0
                        root.index = data.index || 0
                        root.visualCenter = root.index
                    }
                    root.syncItems()
                    Qt.callLater(() => root.slideCards = true)
                } catch (err) {
                    console.warn("wallpaper list failed", err)
                }
            }
        }
    }

    Process {
        id: saveProc
        command: ["python3", Theme.scripts + "/wallpaper-lib.py", "save", "{}"]
    }

    Timer {
        id: closeTimer
        interval: 180
        onTriggered: {
            ShellState.hidePanels()
            root.busy = ""
        }
    }


    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.hidePanels()
        onWheel: wheel => root.step(wheel.angleDelta.y > 0 || wheel.angleDelta.x > 0 ? 1 : -1)
    }

    Column {
        anchors.centerIn: parent
        spacing: 12
        width: parent.width

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            height: 32
            radius: 16
            color: "#f512141b"
            width: heading.implicitWidth + 28
            Row {
                id: heading
                anchors.centerIn: parent
                spacing: 10
                Text { text: "COLLECTION"; color: "#d5dbe8"; font.family: Theme.font; font.pixelSize: 11 }
                Text { text: "·"; color: "#e4e8f0"; font.family: Theme.font; font.pixelSize: 12 }
                Text { text: root.collectionName; color: "#ffffff"; font.family: Theme.font; font.pixelSize: 16 }
                Rectangle {
                    height: 18
                    radius: 10
                    color: "#1cffffff"
                    width: countLabel.implicitWidth + 16
                    Text {
                        id: countLabel
                        anchors.centerIn: parent
                        text: root.items.length + (root.items.length === 1 ? " wallpaper" : " wallpapers")
                        color: "#d7dbe4"
                        font.family: Theme.font
                        font.pixelSize: 11
                    }
                }
            }
        }

        Item {
            width: parent.width
            height: Math.round(root.height * 0.48)

            Repeater {
                model: root.library
                delegate: Item {
                    readonly property int itemIndex: {
                        const file = modelData.file
                        for (let i = 0; i < root.items.length; i++) {
                            if (root.items[i].file === file)
                                return i
                        }
                        return -1
                    }
                    readonly property real offset: {
                        if (itemIndex < 0)
                            return 99
                        let raw = itemIndex - root.visualCenter
                        const count = root.items.length
                        if (count > 0) {
                            while (raw > count / 2) raw -= count
                            while (raw < -count / 2) raw += count
                        }
                        return raw
                    }
                    visible: itemIndex >= 0 && Math.abs(offset) < 4.2
                    width: 240
                    height: 360
                    x: parent.width / 2 + offset * 300 - width / 2
                    y: parent.height / 2 - height / 2
                    scale: Math.abs(offset) < 0.5 ? 1.2 : 1
                    rotation: Math.max(-1, Math.min(1, offset)) * 8
                    opacity: Math.max(0.18, 1 - Math.max(0, Math.abs(offset) - 3))
                    z: 10 - Math.abs(offset)

                    Rectangle {
                        anchors.fill: parent
                        radius: 16
                        color: "#27272f"
                        clip: true
                        border.width: Math.abs(offset) < 0.5 ? 2 : 0
                        border.color: "#e0f5f7ff"
                        Image {
                            anchors.fill: parent
                            source: modelData.thumb ? ("file://" + modelData.thumb) : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: false
                            cache: true
                            sourceSize.width: 576
                            sourceSize.height: 864
                        }
                        Rectangle {
                            visible: modelData.video
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: 10
                            radius: 10
                            color: "#db14161c"
                            width: 28
                            height: 22
                            Text { anchors.centerIn: parent; text: "▶"; color: "white"; font.pixelSize: 11 }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (itemIndex === root.index)
                                root.confirm()
                            else if (itemIndex >= 0) {
                                root.index = itemIndex
                                root.visualCenter = itemIndex
                                root.syncItems()
                            }
                        }
                    }

                    Behavior on x { enabled: root.slideCards; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on scale { enabled: root.slideCards; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on rotation { enabled: root.slideCards; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on opacity { enabled: root.slideCards; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                }
            }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 520
            height: 52
            radius: 16
            color: "#f512141b"
            Row {
                anchors.centerIn: parent
                spacing: 9
                Rectangle {
                    visible: !!root.selected
                    height: 18
                    radius: 10
                    color: "#1cffffff"
                    width: kindLabel.implicitWidth + 16
                    Text {
                        id: kindLabel
                        anchors.centerIn: parent
                        text: root.selected ? ((root.selected.kind === "live" || root.selected.video) ? "VIDEO" : "IMAGE") : ""
                        color: "#d7dbe4"
                        font.family: Theme.font
                        font.pixelSize: 11
                    }
                }
                Text {
                    text: root.busy || (root.selected ? root.selected.file.split("/").pop() : (root.items.length ? "Nothing here" : "No wallpapers"))
                    color: "#ffffff"
                    font.family: Theme.font
                    font.pixelSize: 16
                }
            }
        }
    }

}
