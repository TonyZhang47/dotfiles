import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "components"

PanelWindow {
    id: root
    visible: ShellState.open === "settings"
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
            if (passSsid) { passSsid = ""; passBuf = ""; return }
            ShellState.hidePanels()
        }
        Keys.onPressed: event => {
            if (!passSsid)
                return
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                systemCmd(["wifi", "connect", passSsid, passBuf])
                passSsid = ""
                passBuf = ""
                return
            }
            if (event.key === Qt.Key_Backspace) {
                passBuf = passBuf.slice(0, -1)
                return
            }
            if (event.text && event.text >= " ")
                passBuf += event.text
        }
    }

    property string section: "display"
    property var look: ({
        gaps_in: 9, gaps_out: 18, rounding: 14, border_size: 0, blur: true, blur_size: 5, blur_passes: 2,
        animations: true, shadow: true, cursor_size: 20, repeat_rate: 25, repeat_delay: 300, sensitivity: 1,
        kb_variant: "dvorak", accel_profile: "flat", natural_scroll: false, tap_to_click: true, scroll_factor: 0.7,
        vrr: 0, night_temp: 3500, wallpaper_transition: "random", wallpaper_duration: 1.8,
        idle_dim: 60, idle_lock: 300, idle_sleep: 1800
    })
    property string passSsid: ""
    property string passBuf: ""

    readonly property var sections: [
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
        ["about", "About", "󰋗"]
    ]

    function commit(patch, preview) {
        look = Object.assign({}, look, patch)
        const args = ["python3", Theme.scripts + "/settings.py", "set", JSON.stringify(look)]
        if (preview)
            args.push("--preview")
        ShellState.run(args)
    }

    function systemCmd(args) {
        sysProc.command = ["python3", Theme.scripts + "/system.py"].concat(args)
        sysProc.running = true
    }

    function duration(seconds) {
        if (seconds < 90) return seconds + "s"
        const minutes = Math.round(seconds / 60)
        if (minutes < 60) return minutes + " min"
        const hours = Math.floor(minutes / 60)
        const rest = minutes % 60
        return rest ? (hours + " h " + rest + " min") : (hours + " h")
    }

    onVisibleChanged: {
        if (!visible) {
            passSsid = ""
            passBuf = ""
            return
        }
        Sys.refreshLook()
        Sys.refreshSystem()
        keys.forceActiveFocus()
    }

    Connections {
        target: Sys
        function onLookChanged() {
            if (Sys.look && Object.keys(Sys.look).length)
                root.look = Object.assign({}, root.look, Sys.look)
        }
    }

    Process {
        id: sysProc
        onRunningChanged: if (!running) Sys.refreshSystem()
    }

    Timer {
        interval: 3000
        running: root.visible
        repeat: true
        onTriggered: Sys.refreshSystem()
    }


    MouseArea { anchors.fill: parent; onClicked: ShellState.hidePanels() }

    Rectangle {
        width: 860
        height: 680
        radius: 22
        color: Theme.background
        border.color: Theme.color2
        anchors.centerIn: parent
        clip: true
        MouseArea { anchors.fill: parent }

        Row {
            anchors.fill: parent

            Rectangle {
                width: 208
                height: parent.height
                color: Theme.mix(Theme.background, Theme.color1, 62)
                Column {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 4
                    Row {
                        spacing: 10
                        height: 42
                        Text { text: "󰒓"; color: Theme.color6; font.family: Theme.font; font.pixelSize: 18; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: "Settings"; color: Theme.color7; font.family: Theme.font; font.bold: true; font.pixelSize: 22; anchors.verticalCenter: parent.verticalCenter }
                    }
                    Repeater {
                        model: root.sections
                        Rectangle {
                            width: 184
                            height: 36
                            radius: 12
                            color: root.section === modelData[0] ? Theme.color2 : "transparent"
                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                spacing: 10
                                Text { text: modelData[2]; color: root.section === modelData[0] ? Theme.color7 : Theme.color5; font.family: Theme.font; font.pixelSize: 15; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: modelData[1]; color: root.section === modelData[0] ? Theme.color7 : Theme.color5; font.family: Theme.font; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                            }
                            MouseArea { anchors.fill: parent; onClicked: root.section = modelData[0] }
                        }
                    }
                }
            }

            Flickable {
                width: parent.width - 208
                height: parent.height
                contentHeight: page.implicitHeight + 40
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: page
                    width: parent.width - 44
                    x: 22
                    y: 22
                    spacing: 12

                    // NETWORK
                    Column {
                        visible: root.section === "network"
                        width: parent.width
                        spacing: 12
                        Text { text: "Network"; color: Theme.color7; font.family: Theme.font; font.bold: true; font.pixelSize: 22 }
                        Rectangle {
                            width: parent.width
                            height: 56
                            radius: 12
                            color: Theme.mix(Theme.background, Theme.color1, 78)
                            Row {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 10
                                Column {
                                    width: parent.width - 160
                                    Text { text: "Wi-Fi"; color: Theme.color7; font.family: Theme.font; font.pixelSize: 13 }
                                    Text {
                                        text: Sys.system.ethernet ? ("Ethernet · " + Sys.system.ethernet) : (Sys.system.wifi_on ? "On" : "Off")
                                        color: Theme.color5
                                        font.family: Theme.font
                                        font.pixelSize: 12
                                    }
                                }
                                Chip { label: Sys.system.wifi_on ? "On" : "Off"; on: !!Sys.system.wifi_on; onClicked: root.systemCmd(["wifi", Sys.system.wifi_on ? "off" : "on"]) }
                                Chip { label: "Refresh"; onClicked: root.systemCmd(["wifi", "rescan"]) }
                            }
                        }
                        Text {
                            visible: root.passSsid !== ""
                            text: "Password for " + root.passSsid + ": " + (root.passBuf ? "•".repeat(root.passBuf.length) : "Type the password, then Enter")
                            color: Theme.color7
                            font.family: Theme.font
                            font.pixelSize: 14
                        }
                        Repeater {
                            model: Sys.system.wifi || []
                            Rectangle {
                                width: page.width
                                height: 42
                                radius: 12
                                color: Theme.mix(Theme.background, Theme.color1, 78)
                                Row {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 10
                                    Text { text: modelData.signal + "%"; color: Theme.color5; font.family: Theme.font; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                                    Text { width: parent.width - 140; text: modelData.ssid; color: Theme.color7; font.family: Theme.font; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                                    Text {
                                        text: modelData.active ? "Connected" : (modelData.saved ? "Saved" : (modelData.security && modelData.security !== "--" ? "Locked" : "Open"))
                                        color: Theme.color5
                                        font.family: Theme.font
                                        font.pixelSize: 12
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        if (modelData.active) { root.systemCmd(["wifi", "disconnect"]); return }
                                        if (!modelData.saved && modelData.security && modelData.security !== "--" && modelData.security !== "OWE") {
                                            root.passSsid = modelData.ssid
                                            root.passBuf = ""
                                            return
                                        }
                                        root.systemCmd(["wifi", "connect", modelData.ssid])
                                    }
                                }
                            }
                        }
                    }

                    // BLUETOOTH
                    Column {
                        visible: root.section === "bluetooth"
                        width: parent.width
                        spacing: 12
                        Text { text: "Bluetooth"; color: Theme.color7; font.family: Theme.font; font.bold: true; font.pixelSize: 22 }
                        Row {
                            spacing: 6
                            Chip { label: Sys.system.bt_on ? "On" : "Off"; on: !!Sys.system.bt_on; onClicked: root.systemCmd(["bt", Sys.system.bt_on ? "off" : "on"]) }
                            Chip { label: "Scan"; onClicked: root.systemCmd(["bt", "scan"]) }
                        }
                        Repeater {
                            model: Sys.system.bt || []
                            Rectangle {
                                width: page.width
                                height: 42
                                radius: 12
                                color: Theme.mix(Theme.background, Theme.color1, 78)
                                Row {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    Text { width: parent.width - 90; text: modelData.name; color: Theme.color7; font.family: Theme.font; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                                    Text { text: modelData.connected ? "Connected" : (modelData.paired ? "Paired" : "Nearby"); color: Theme.color5; font.family: Theme.font; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                                }
                                MouseArea { anchors.fill: parent; onClicked: root.systemCmd(["bt", "toggle", modelData.mac]) }
                            }
                        }
                    }

                    // SOUND
                    Column {
                        visible: root.section === "sound"
                        width: parent.width
                        spacing: 12
                        Text { text: "Sound"; color: Theme.color7; font.family: Theme.font; font.bold: true; font.pixelSize: 22 }
                        Text { text: Sys.system.sink || "Output"; color: Theme.color5; font.family: Theme.font; font.pixelSize: 12 }
                        SliderLine {
                            name: "Volume"
                            value: Sys.system.volume || 0
                            min: 0
                            max: 100
                            step: 1
                            text: Sys.system.muted ? "Muted" : ((Sys.system.volume || 0) + "%")
                            onChanged: v => root.systemCmd(["audio", "volume", String(Math.round(v))])
                        }
                        Row {
                            spacing: 6
                            Chip { label: Sys.system.muted ? "Unmute" : "Mute"; on: !!Sys.system.muted; onClicked: root.systemCmd(["audio", "mute"]) }
                            Chip { label: "Mixer"; onClicked: root.systemCmd(["mixer"]) }
                        }
                        Text { text: Sys.system.source || "Microphone"; color: Theme.color6; font.family: Theme.font; font.pixelSize: 11 }
                        SliderLine {
                            name: "Mic"
                            value: Sys.system.mic || 0
                            min: 0
                            max: 100
                            step: 1
                            text: Sys.system.mic_muted ? "Muted" : ((Sys.system.mic || 0) + "%")
                            onChanged: v => root.systemCmd(["audio", "mic", String(Math.round(v))])
                        }
                        Chip { label: Sys.system.mic_muted ? "Unmute mic" : "Mute mic"; on: !!Sys.system.mic_muted; onClicked: root.systemCmd(["audio", "mic-mute"]) }
                    }

                    // POWER
                    Column {
                        visible: root.section === "power"
                        width: parent.width
                        spacing: 12
                        Text { text: "Power"; color: Theme.color7; font.family: Theme.font; font.bold: true; font.pixelSize: 22 }
                        FactLine { name: "Battery"; value: (Sys.system.battery || 0) + "% · " + (Sys.system.battery_status || "Unknown") + (Sys.system.time_left ? (" · " + Sys.system.time_left) : "") }
                        FactLine { name: "Mode"; value: Sys.system.profile || "—" }
                        SliderLine {
                            name: "Brightness"
                            value: Sys.system.brightness || 1
                            min: 1
                            max: 100
                            step: 1
                            text: (Sys.system.brightness || 0) + "%"
                            onChanged: v => root.systemCmd(["brightness", String(Math.max(1, Math.round(v)))])
                        }
                        Row {
                            spacing: 10
                            Column {
                                Text { text: "Idle lock"; color: Theme.color7; font.family: Theme.font; font.pixelSize: 13 }
                                Text { text: "Dim, lock, then sleep. The lid still locks either way."; color: Theme.color5; font.family: Theme.font; font.pixelSize: 12 }
                            }
                            Chip { label: Sys.system.idle ? "On" : "Off"; on: !!Sys.system.idle; onClicked: root.systemCmd(["idle", "toggle"]) }
                        }
                        SliderLine {
                            name: "Dim"
                            value: root.look.idle_dim
                            min: 30
                            max: 300
                            step: 15
                            text: root.duration(root.look.idle_dim)
                            onChanged: v => {
                                const dim = Math.round(v / 15) * 15
                                root.commit({ idle_dim: dim, idle_lock: Math.max(root.look.idle_lock, dim + 15), idle_sleep: Math.max(root.look.idle_sleep, Math.max(root.look.idle_lock, dim + 15) + 60) })
                            }
                        }
                        SliderLine {
                            name: "Lock"
                            value: root.look.idle_lock
                            min: 60
                            max: 1800
                            step: 30
                            text: root.duration(root.look.idle_lock)
                            onChanged: v => {
                                const lock = Math.max(Math.round(v / 30) * 30, root.look.idle_dim + 15)
                                root.commit({ idle_lock: lock, idle_sleep: Math.max(root.look.idle_sleep, lock + 60) })
                            }
                        }
                        SliderLine {
                            name: "Sleep"
                            value: root.look.idle_sleep
                            min: 300
                            max: 7200
                            step: 60
                            text: root.duration(root.look.idle_sleep)
                            onChanged: v => root.commit({ idle_sleep: Math.max(Math.round(v / 60) * 60, root.look.idle_lock + 60) })
                        }
                        Row {
                            spacing: 6
                            Chip { label: "Lock now"; onClicked: root.systemCmd(["lock"]) }
                            Chip { label: "Suspend"; onClicked: root.systemCmd(["suspend"]) }
                        }
                    }

                    // DISPLAY
                    Column {
                        visible: root.section === "display"
                        width: parent.width
                        spacing: 12
                        Text {
                            text: Sys.panel ? (Sys.panel.name + (Sys.panel.model ? ("  ·  " + Sys.panel.model) : "")) : "Display"
                            color: Theme.color7
                            font.family: Theme.font
                            font.bold: true
                            font.pixelSize: 22
                        }
                        Text { text: "Resolution"; color: Theme.color6; font.family: Theme.font; font.pixelSize: 11 }
                        Flow {
                            width: parent.width
                            spacing: 6
                            Repeater {
                                model: Sys.panel ? [...new Set((Sys.panel.modes || []).map(m => m.res))] : []
                                Chip {
                                    label: String(modelData).replace("x", "×")
                                    on: Sys.panel && Sys.panel.pickRes === modelData
                                    onClicked: {
                                        const next = Object.assign({}, Sys.panel, { pickRes: modelData })
                                        Sys.panel = next
                                    }
                                }
                            }
                        }
                        Text { text: "Refresh rate"; color: Theme.color6; font.family: Theme.font; font.pixelSize: 11 }
                        Flow {
                            width: parent.width
                            spacing: 6
                            Repeater {
                                model: {
                                    if (!Sys.panel) return []
                                    const rates = [...new Set((Sys.panel.modes || []).filter(m => m.res === Sys.panel.pickRes).map(m => m.rate))]
                                    if (!rates.includes(Sys.panel.rate)) rates.push(Sys.panel.rate)
                                    return rates.sort((a,b) => b-a)
                                }
                                Chip {
                                    label: modelData + " Hz"
                                    on: Sys.panel && Sys.panel.pickRate === modelData
                                    onClicked: Sys.panel = Object.assign({}, Sys.panel, { pickRate: modelData })
                                }
                            }
                        }
                        Text { text: "Scale"; color: Theme.color6; font.family: Theme.font; font.pixelSize: 11 }
                        Flow {
                            width: parent.width
                            spacing: 6
                            Repeater {
                                model: [1, 1.25, 1.5, 1.75, 2]
                                Chip {
                                    label: Math.round(modelData * 100) + "%"
                                    on: Sys.panel && Math.abs(Sys.panel.pickScale - modelData) < 0.02
                                    onClicked: Sys.panel = Object.assign({}, Sys.panel, { pickScale: modelData })
                                }
                            }
                        }
                        Row {
                            spacing: 10
                            Column {
                                Text { text: "Variable refresh rate"; color: Theme.color7; font.family: Theme.font; font.pixelSize: 13 }
                                Text { text: "Always on, including Super+B fullscreen"; color: Theme.color5; font.family: Theme.font; font.pixelSize: 12 }
                            }
                            Chip { label: root.look.vrr === 0 ? "Off" : "On"; on: root.look.vrr !== 0; onClicked: root.commit({ vrr: root.look.vrr === 0 ? 1 : 0 }) }
                        }
                        Chip {
                            label: "Apply"
                            on: Sys.panel && (Sys.panel.pickRes !== Sys.panel.res || Sys.panel.pickRate !== Sys.panel.rate || Math.abs(Sys.panel.pickScale - Sys.panel.scale) > 0.02)
                            onClicked: {
                                if (!Sys.panel) return
                                ShellState.run(["python3", Theme.scripts + "/settings.py", "display", Sys.panel.name, Sys.panel.pickRes, String(Sys.panel.pickRate), String(Sys.panel.pickScale)])
                                Sys.panel = Object.assign({}, Sys.panel, { res: Sys.panel.pickRes, rate: Sys.panel.pickRate, scale: Sys.panel.pickScale })
                            }
                        }
                        Text { text: "Night light"; color: Theme.color6; font.family: Theme.font; font.pixelSize: 11 }
                        SliderLine {
                            name: "Warmth"
                            value: root.look.night_temp
                            min: 2500
                            max: 6500
                            step: 50
                            text: root.look.night_temp + " K"
                            onChanged: v => root.commit({ night_temp: Math.round(v / 50) * 50 })
                        }
                    }

                    // WALLPAPER
                    Column {
                        visible: root.section === "wallpaper"
                        width: parent.width
                        spacing: 12
                        Text { text: "Wallpaper"; color: Theme.color7; font.family: Theme.font; font.bold: true; font.pixelSize: 22 }
                        Text {
                            width: parent.width
                            wrapMode: Text.Wrap
                            text: "Circle and Shrink open from the cursor. Picking one plays it on the current wallpaper. Videos go in ~/.config/live-wallpapers."
                            color: Theme.color5
                            font.family: Theme.font
                            font.pixelSize: 12
                        }
                        Flow {
                            width: parent.width
                            spacing: 6
                            Repeater {
                                model: [["fade","Fade"],["grow","Circle"],["outer","Shrink"],["center","Center"],["wipe","Wipe"],["wave","Wave"],["slide","Slide"],["random","Random"]]
                                Chip {
                                    label: modelData[1]
                                    on: root.look.wallpaper_transition === modelData[0]
                                    onClicked: root.commit({ wallpaper_transition: modelData[0] }, true)
                                }
                            }
                        }
                        SliderLine {
                            name: "Speed"
                            value: root.look.wallpaper_duration
                            min: 0.4
                            max: 3.2
                            step: 0.1
                            text: Number(root.look.wallpaper_duration).toFixed(1) + "s"
                            onChanged: v => root.commit({ wallpaper_duration: Math.round(v * 10) / 10 })
                        }
                    }

                    // APPEARANCE
                    Column {
                        visible: root.section === "appearance"
                        width: parent.width
                        spacing: 12
                        Text { text: "Appearance"; color: Theme.color7; font.family: Theme.font; font.bold: true; font.pixelSize: 22 }
                        SliderLine {
                            name: "Gaps in"
                            value: root.look.gaps_in
                            min: 0
                            max: 30
                            step: 1
                            text: String(root.look.gaps_in)
                            onChanged: v => root.commit({ gaps_in: Math.round(v) })
                        }
                        SliderLine {
                            name: "Gaps out"
                            value: root.look.gaps_out
                            min: 0
                            max: 48
                            step: 1
                            text: String(root.look.gaps_out)
                            onChanged: v => root.commit({ gaps_out: Math.round(v) })
                        }
                        SliderLine {
                            name: "Rounding"
                            value: root.look.rounding
                            min: 0
                            max: 30
                            step: 1
                            text: String(root.look.rounding)
                            onChanged: v => root.commit({ rounding: Math.round(v) })
                        }
                        SliderLine {
                            name: "Border"
                            value: root.look.border_size
                            min: 0
                            max: 8
                            step: 1
                            text: String(root.look.border_size)
                            onChanged: v => root.commit({ border_size: Math.round(v) })
                        }
                        SliderLine {
                            name: "Blur"
                            value: root.look.blur_size
                            min: 1
                            max: 16
                            step: 1
                            text: root.look.blur ? String(root.look.blur_size) : "Off"
                            onChanged: v => root.commit({ blur_size: Math.round(v), blur: true })
                        }
                        SliderLine {
                            name: "Passes"
                            value: root.look.blur_passes
                            min: 1
                            max: 4
                            step: 1
                            text: String(root.look.blur_passes)
                            onChanged: v => root.commit({ blur_passes: Math.round(v), blur: true })
                        }
                        SliderLine {
                            name: "Cursor"
                            value: root.look.cursor_size
                            min: 16
                            max: 40
                            step: 2
                            text: String(root.look.cursor_size)
                            onChanged: v => root.commit({ cursor_size: Math.round(v / 2) * 2 })
                        }
                        Row {
                            spacing: 6
                            Chip { label: "Shadow on"; on: !!root.look.shadow; onClicked: root.commit({ shadow: true }) }
                            Chip { label: "Shadow off"; on: !root.look.shadow; onClicked: root.commit({ shadow: false }) }
                        }
                        Row {
                            spacing: 6
                            Chip { label: "Blur on"; on: !!root.look.blur; onClicked: root.commit({ blur: true }) }
                            Chip { label: "Blur off"; on: !root.look.blur; onClicked: root.commit({ blur: false }) }
                            Chip { label: "Motion on"; on: !!root.look.animations; onClicked: root.commit({ animations: true }) }
                            Chip { label: "Motion off"; on: !root.look.animations; onClicked: root.commit({ animations: false }) }
                        }
                    }

                    // INPUT
                    Column {
                        visible: root.section === "input"
                        width: parent.width
                        spacing: 12
                        Text { text: "Input"; color: Theme.color7; font.family: Theme.font; font.bold: true; font.pixelSize: 22 }
                        Text { text: "Keyboard layout"; color: Theme.color6; font.family: Theme.font; font.pixelSize: 11 }
                        Row {
                            spacing: 6
                            Chip { label: "Dvorak"; on: root.look.kb_variant === "dvorak"; onClicked: root.commit({ kb_variant: "dvorak" }) }
                            Chip { label: "US"; on: root.look.kb_variant === ""; onClicked: root.commit({ kb_variant: "" }) }
                            Chip { label: "Colemak"; on: root.look.kb_variant === "colemak"; onClicked: root.commit({ kb_variant: "colemak" }) }
                        }
                        Row {
                            spacing: 6
                            Chip { label: "Natural scroll"; on: !!root.look.natural_scroll; onClicked: root.commit({ natural_scroll: !root.look.natural_scroll }) }
                            Chip { label: "Tap to click"; on: !!root.look.tap_to_click; onClicked: root.commit({ tap_to_click: !root.look.tap_to_click }) }
                            Chip { label: root.look.accel_profile === "flat" ? "Speed: flat" : "Speed: adaptive"; on: root.look.accel_profile === "adaptive"; onClicked: root.commit({ accel_profile: root.look.accel_profile === "flat" ? "adaptive" : "flat" }) }
                        }
                        SliderLine {
                            name: "Pointer"
                            value: root.look.sensitivity
                            min: -1
                            max: 1
                            step: 0.05
                            text: Number(root.look.sensitivity).toFixed(2)
                            onChanged: v => root.commit({ sensitivity: Math.round(v * 20) / 20 })
                        }
                        SliderLine {
                            name: "Repeat"
                            value: root.look.repeat_rate
                            min: 10
                            max: 60
                            step: 1
                            text: String(root.look.repeat_rate)
                            onChanged: v => root.commit({ repeat_rate: Math.round(v) })
                        }
                        SliderLine {
                            name: "Delay"
                            value: root.look.repeat_delay
                            min: 150
                            max: 700
                            step: 10
                            text: String(root.look.repeat_delay)
                            onChanged: v => root.commit({ repeat_delay: Math.round(v / 10) * 10 })
                        }
                        SliderLine {
                            name: "Scroll"
                            value: root.look.scroll_factor
                            min: 0.1
                            max: 1
                            step: 0.05
                            text: Number(root.look.scroll_factor).toFixed(2)
                            onChanged: v => root.commit({ scroll_factor: Math.round(v * 20) / 20 })
                        }
                    }

                    // NOTIFICATIONS
                    Column {
                        visible: root.section === "notifications"
                        width: parent.width
                        spacing: 12
                        Text { text: "Notifications"; color: Theme.color7; font.family: Theme.font; font.bold: true; font.pixelSize: 22 }
                        Row {
                            spacing: 10
                            Column {
                                Text { text: "Do not disturb"; color: Theme.color7; font.family: Theme.font; font.pixelSize: 13 }
                                Text { text: "New toasts stay hidden until this is off."; color: Theme.color5; font.family: Theme.font; font.pixelSize: 12 }
                            }
                            Chip { label: Sys.system.dnd ? "On" : "Off"; on: !!Sys.system.dnd; onClicked: root.systemCmd(["dnd", "toggle"]) }
                        }
                        Chip { label: "Notification history"; onClicked: ShellState.show("notifications") }
                        Text { text: "Super+Shift+N opens the same history."; color: Theme.color5; font.family: Theme.font; font.pixelSize: 12 }
                    }

                    // KEYBINDS
                    Column {
                        visible: root.section === "keybinds"
                        width: parent.width
                        spacing: 8
                        Text { text: "Keybinds"; color: Theme.color7; font.family: Theme.font; font.bold: true; font.pixelSize: 22 }
                        Text { text: "Volume, brightness, and media keys stay on the laptop row."; color: Theme.color5; font.family: Theme.font; font.pixelSize: 12 }
                        Repeater {
                            model: [
                                ["Open", [["Super + Space", "Search apps"], ["Super + Shift + Space", "Run a command"], ["Super + ,", "Terminal"], ["Super + T", "Browser"], ["Super + E", "Files"], ["Super + J", "Music"]]],
                                ["Windows", [["Super + '", "Close window"], ["Super + H", "Float"], ["Super + B", "Fullscreen"], ["Super + Tab", "Zoom out and scroll desktops"], ["Alt + Tab", "Last window"]]],
                                ["System", [["Super + L", "Power, clock, and stats"], ["Super + F", "VPN"], ["Super + C", "Idle lock"], ["Super + R", "Warm light"], ["Super + Shift + ,", "Settings"], ["Super + Shift + N", "Notifications"], ["Super + Shift + T", "Wallpapers"]]]
                            ]
                            Column {
                                width: page.width
                                spacing: 6
                                Text { text: modelData[0]; color: Theme.color6; font.family: Theme.font; font.pixelSize: 11 }
                                Repeater {
                                    model: modelData[1]
                                    Rectangle {
                                        width: page.width
                                        height: 36
                                        radius: 12
                                        color: Theme.mix(Theme.background, Theme.color1, 78)
                                        Text { anchors.left: parent.left; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter; width: 180; text: modelData[0]; color: Theme.color6; font.family: Theme.font; font.pixelSize: 13 }
                                        Text { anchors.left: parent.left; anchors.leftMargin: 200; anchors.verticalCenter: parent.verticalCenter; text: modelData[1]; color: Theme.color5; font.family: Theme.font; font.pixelSize: 12 }
                                    }
                                }
                            }
                        }
                    }

                    // ABOUT
                    Column {
                        visible: root.section === "about"
                        width: parent.width
                        spacing: 8
                        Text { text: "About"; color: Theme.color7; font.family: Theme.font; font.bold: true; font.pixelSize: 22 }
                        FactLine { name: "Time"; value: Sys.system.now || "—" }
                        FactLine { name: "Timezone"; value: Sys.system.timezone || "—" }
                        Row {
                            spacing: 10
                            Text { width: 156; text: "Network time"; color: Theme.color6; font.family: Theme.font; font.pixelSize: 13 }
                            Text { text: Sys.system.ntp ? "On" : "Off"; color: Theme.color5; font.family: Theme.font; font.pixelSize: 12 }
                            Chip { label: Sys.system.ntp ? "On" : "Off"; on: !!Sys.system.ntp; onClicked: root.systemCmd(["ntp", "toggle"]) }
                        }
                        FactLine { name: "Name"; value: Sys.system.host || "—" }
                        FactLine { name: "User"; value: Sys.system.user || "—" }
                        FactLine { name: "System"; value: Sys.system.os || "—" }
                        FactLine { name: "Kernel"; value: Sys.system.kernel || "—" }
                        FactLine { name: "Desktop"; value: Sys.system.desktop || "Quickshell" }
                        FactLine { name: "Processor"; value: Sys.system.cpu || "—" }
                        FactLine { name: "Memory"; value: Sys.system.mem || "—" }
                        FactLine { name: "Disk"; value: (Sys.system.disk || "") + " on home" }
                        FactLine { name: "Uptime"; value: Sys.system.uptime || "—" }
                    }
                }
            }
        }
    }

    component FactLine: Rectangle {
        property string name
        property string value
        width: page.width
        height: 44
        radius: 12
        color: Theme.mix(Theme.background, Theme.color1, 78)
        Text { anchors.left: parent.left; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter; width: 156; text: parent.name; color: Theme.color6; font.family: Theme.font; font.pixelSize: 13 }
        Text { anchors.left: parent.left; anchors.leftMargin: 176; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: parent.value; elide: Text.ElideRight; color: Theme.color5; font.family: Theme.font; font.pixelSize: 12 }
    }

    component SliderLine: Rectangle {
        property string name
        property real value
        property real min
        property real max
        property real step
        property string text
        signal changed(real v)
        width: page.width
        height: 44
        radius: 12
        color: Theme.mix(Theme.background, Theme.color1, 78)
        Row {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10
            Text { width: 96; text: parent.parent.name; color: Theme.color7; font.family: Theme.font; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
            SliderBar {
                width: parent.width - 180
                anchors.verticalCenter: parent.verticalCenter
                min: parent.parent.min
                max: parent.parent.max
                step: parent.parent.step
                value: parent.parent.value
                onMoved: next => parent.parent.changed(next)
            }
            Text { width: 64; text: parent.parent.text; color: Theme.color6; font.family: Theme.font; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
        }
    }
}
