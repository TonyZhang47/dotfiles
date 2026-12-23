import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: root
    visible: ShellState.open === "launcher"
    focusable: true
    exclusiveZone: 0
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.namespace: "quickshell"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    property var rows: []
    property int sel: 0

    function refresh() {
        queryProc.command = ["python3", Theme.scripts + "/launcher.py", "query", search.text]
        queryProc.running = true
    }

    function activate(row, terminal) {
        if (!row || !row.value)
            return
        ShellState.hidePanels()
        if (row.action === "app")
            ShellState.python("launcher.py", ["open", row.value])
        else if (row.action === "copy")
            ShellState.python("launcher.py", ["copy", row.value])
        else if (row.action === "browse")
            ShellState.python("launcher.py", ["browse", row.value])
        else if (row.action === "run") {
            const args = ["run", row.value]
            if (terminal)
                args.push("--terminal")
            ShellState.python("launcher.py", args)
        }
    }

    function glyph(kind) {
        if (kind === "answer") return "="
        if (kind === "web") return "?"
        if (kind === "run") return ">"
        return "󰣆"
    }

    onVisibleChanged: {
        if (!visible)
            return
        search.text = ""
        sel = 0
        refresh()
        search.forceActiveFocus()
    }

    Process {
        id: queryProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse(text)
                    root.rows = parsed.rows || []
                    root.sel = 0
                } catch (err) {
                    root.rows = []
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.hidePanels()
    }

    Rectangle {
        width: 560
        height: 520
        radius: 16
        color: Theme.background
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -40

        MouseArea { anchors.fill: parent }

        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            Rectangle {
                width: parent.width
                height: 42
                radius: 12
                color: Theme.mix(Theme.background, Theme.color1, 55)

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10

                    Text {
                        text: "󰍉"
                        color: Theme.color5
                        font.family: Theme.font
                        font.pixelSize: 14
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    TextInput {
                        id: search
                        width: parent.width - 120
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.color7
                        font.family: Theme.font
                        font.bold: true
                        font.pixelSize: 16
                        clip: true
                        onTextChanged: root.refresh()
                        Keys.onEscapePressed: ShellState.hidePanels()
                        Keys.onUpPressed: root.sel = Math.max(0, root.sel - 1)
                        Keys.onDownPressed: root.sel = Math.min(root.rows.length - 1, root.sel + 1)
                        Keys.onTabPressed: root.sel = Math.min(root.rows.length - 1, root.sel + 1)
                        Keys.onReturnPressed: event => root.activate(root.rows[root.sel], event.modifiers & Qt.ControlModifier)
                        Keys.onEnterPressed: event => root.activate(root.rows[root.sel], event.modifiers & Qt.ControlModifier)
                    }

                    Text {
                        text: "=   >   ?"
                        color: Theme.color5
                        font.family: Theme.font
                        font.pixelSize: 13
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Text {
                    visible: search.text === ""
                    anchors.left: parent.left
                    anchors.leftMargin: 36
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Search apps"
                    color: Theme.color4
                    font.family: Theme.font
                    font.bold: true
                    font.pixelSize: 16
                }
            }

            ListView {
                id: list
                width: parent.width
                height: parent.height - 50
                clip: true
                model: root.rows
                currentIndex: root.sel
                spacing: 4
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    width: list.width
                    height: subtitleText.text ? 52 : 44
                    radius: 12
                    color: index === root.sel ? Theme.mix(Theme.background, Theme.color2, 35) : "transparent"

                    Row {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 12

                        Image {
                            width: 28
                            height: 28
                            visible: modelData.kind === "app" && modelData.icon
                            source: modelData.icon ? Quickshell.iconPath(modelData.icon, true) : ""
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            visible: !(modelData.kind === "app" && modelData.icon)
                            text: root.glyph(modelData.kind)
                            color: Theme.color6
                            font.family: Theme.font
                            font.pixelSize: 18
                            width: 28
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 48
                            Text {
                                width: parent.width
                                text: modelData.title
                                elide: Text.ElideRight
                                color: Theme.color7
                                font.family: Theme.font
                                font.bold: true
                                font.pixelSize: 14
                            }
                            Text {
                                id: subtitleText
                                width: parent.width
                                visible: text !== ""
                                text: modelData.subtitle || ""
                                elide: Text.ElideRight
                                color: Theme.color5
                                font.family: Theme.font
                                font.pixelSize: 12
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: root.sel = index
                        onClicked: root.activate(modelData, false)
                    }
                }

                Text {
                    visible: root.rows.length === 0
                    text: "No matches"
                    color: Theme.color5
                    font.family: Theme.font
                    font.pixelSize: 14
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.top: parent.top
                    anchors.topMargin: 12
                }
            }
        }
    }
}
