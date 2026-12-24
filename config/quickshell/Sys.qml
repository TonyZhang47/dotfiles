pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property var uptime: ({ hours: 0, mins: 0 })
    property int volume: 0
    property int brightness: 0
    property bool idle: false
    property bool warm: true
    property int battery: 0
    property string timeLeft: ""
    property int temp: 0
    property int home: 0
    property string homeDetail: ""
    property int cpu: 0
    property int memory: 0
    property int disk: 0
    property int seek: 0
    property string bluetooth: "󰂯"
    property string wifi: "󰤨"
    property string volumeIcon: "󰕾"
    property string music: ""
    property string artist: ""
    property string cover: ""
    property string status: "Stopped"
    property var weather: ({ icon: "☁", temp: "--", temp_c: "--", text: "", city: "" })
    property var workspaces: ({
        active: 1,
        list: [1,2,3,4,5,6,7,8,9,10].map(id => ({ id: id, label: id === 10 ? "0" : String(id), occupied: false }))
    })
    property var notes: ({ dnd: false, notes: [] })
    property var look: ({})
    property var system: ({})
    property var panel: null
    property date now: new Date()

    function refreshStatus() {
        statusProc.running = true
    }

    function refreshNotes() {
        notesProc.running = true
    }

    function refreshLook() {
        lookProc.running = true
        monitorsProc.running = true
    }

    function refreshSystem() {
        systemProc.running = true
    }

    Process {
        id: statusProc
        command: ["python3", Theme.scripts + "/qs-status.py"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text)
                    Sys.uptime = data.uptime || Sys.uptime
                    Sys.volume = data.volume
                    Sys.brightness = data.brightness
                    Sys.idle = data.idle
                    Sys.warm = data.warm
                    Sys.battery = data.battery
                    Sys.timeLeft = data.timeLeft
                    Sys.temp = data.temp
                    Sys.home = data.home
                    Sys.homeDetail = data.homeDetail
                    Sys.cpu = data.cpu
                    Sys.memory = data.memory
                    Sys.disk = data.disk
                    Sys.seek = data.seek
                    Sys.bluetooth = data.bluetooth
                    Sys.wifi = data.wifi
                    Sys.volumeIcon = data.volumeIcon
                    Sys.music = data.music
                    Sys.artist = data.artist
                    Sys.cover = data.cover
                    Sys.status = data.status
                    if (data.weather)
                        Sys.weather = data.weather
                } catch (err) {}
            }
        }
    }

    Process {
        id: notesProc
        command: ["python3", Theme.scripts + "/notifications.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { Sys.notes = JSON.parse(text) } catch (err) {}
            }
        }
    }

    Process {
        id: lookProc
        command: ["python3", Theme.scripts + "/settings.py", "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { Sys.look = JSON.parse(text) } catch (err) {}
            }
        }
    }

    Process {
        id: monitorsProc
        command: ["python3", Theme.scripts + "/settings.py", "monitors"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const items = JSON.parse(text)
                    const item = items.find(mon => String(mon.name || "").startsWith("eDP")) || items[0]
                    if (!item)
                        return
                    Sys.panel = Object.assign({}, item, {
                        pickRes: item.res,
                        pickRate: item.rate,
                        pickScale: item.scale
                    })
                } catch (err) {}
            }
        }
    }

    Process {
        id: systemProc
        command: ["python3", Theme.scripts + "/system.py", "snapshot"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { Sys.system = JSON.parse(text) } catch (err) {}
            }
        }
    }

    Process {
        id: wsProc
        command: ["python3", Theme.scripts + "/bar-workspaces.py"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                try { Sys.workspaces = JSON.parse(data) } catch (err) {}
            }
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            Sys.now = new Date()
            Sys.refreshStatus()
        }
    }

    Timer {
        interval: 1500
        running: true
        repeat: true
        onTriggered: Sys.refreshNotes()
    }

    Component.onCompleted: {
        refreshNotes()
        refreshLook()
        refreshSystem()
    }
}
