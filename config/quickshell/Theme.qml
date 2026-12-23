pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property color background: "#1d2021"
    property color foreground: "#beb4a4"
    property color color0: "#1d2021"
    property color color1: "#2e3335"
    property color color2: "#3a4041"
    property color color3: "#41484a"
    property color color4: "#ac9a7a"
    property color color5: "#b3a386"
    property color color6: "#baaa90"
    property color color7: "#beb4a4"
    property color color8: "#bb8f61"
    property color color13: "#b8a658"
    property string font: "Iosevka Nerd Font Mono"
    property string home: Quickshell.env("HOME")
    property string scripts: home + "/.config/quickshell/scripts"
    property string config: home + "/.config/quickshell"

    function mix(a, b, amount) {
        const t = Math.max(0, Math.min(1, amount / 100))
        return Qt.rgba(
            a.r * t + b.r * (1 - t),
            a.g * t + b.g * (1 - t),
            a.b * t + b.b * (1 - t),
            1
        )
    }

    function parse(text) {
        const pick = (name, fallback) => {
            const match = text.match(new RegExp("\\$" + name + ":\\s*(#[0-9a-fA-F]{6})"))
            return match ? match[1] : fallback
        }
        root.background = pick("background", root.background)
        root.foreground = pick("foreground", root.foreground)
        root.color0 = pick("color0", root.color0)
        root.color1 = pick("color1", root.color1)
        root.color2 = pick("color2", root.color2)
        root.color3 = pick("color3", root.color3)
        root.color4 = pick("color4", root.color4)
        root.color5 = pick("color5", root.color5)
        root.color6 = pick("color6", root.color6)
        root.color7 = pick("color7", root.color7)
        root.color8 = pick("color8", root.color8)
        root.color13 = pick("color13", root.color13)
    }

    FileView {
        id: colors
        path: Theme.config + "/colors.scss"
        watchChanges: true
        onFileChanged: reload()
        onLoadedChanged: if (loaded) Theme.parse(text())
        onAdapterUpdated: Theme.parse(text())
    }

    Component.onCompleted: {
        if (colors.loaded)
            Theme.parse(colors.text())
    }
}
