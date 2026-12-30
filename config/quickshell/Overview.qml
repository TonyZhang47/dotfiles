import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: root
    visible: shown
    focusable: true
    exclusiveZone: 0
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.namespace: "qs-overview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    property bool shown: false
    property bool closing: false
    property real motion: 0
    property real scroll: 0
    property real scrollTo: 0
    property real hScroll: 0
    property real hScrollTo: 0
    property real veil: 0
    property int openedWs: 1
    property int focusWs: 1
    property string selected: ""
    property string rowAnchor: ""
    property string openedAddress: ""
    property bool keyboardLock: false
    property real lockX: -1
    property real lockY: -1
    property string screenSource: ""
    property string wallpaper: ""
    property int wallpaperStamp: 0
    property int thumbStamp: 0
    property bool livePreview: false
    property real sideReveal: 0
    property bool primed: false
    property bool screenReady: false
    property bool coverDesktop: false
    readonly property bool zooming: motionAnim.running || closing
    property bool userMoved: false
    property bool userHMoved: false
    property real wheelHAcc: 0
    property var pendingFocus: null
    property var workspaces: [1]
    property var layoutWindows: ({})
    property var frozenWindows: ({})
    property var windowCache: ({})
    property real closeFromScroll: 0
    property real closeToScroll: 0
    readonly property real zoomTarget: 0.62
    readonly property real gapTarget: 36
    readonly property real zoom: 1 - motion * (1 - zoomTarget)
    readonly property real gap: gapTarget * motion
    readonly property real zoomProgress: motion
    readonly property real monW: {
        const mon = Hyprland.focusedMonitor
        if (!mon)
            return 1920
        const scale = mon.scale || 1
        return Math.max(1, Math.round(mon.width / scale))
    }
    readonly property real monH: {
        const mon = Hyprland.focusedMonitor
        if (!mon)
            return 1200
        const scale = mon.scale || 1
        return Math.max(1, Math.round(mon.height / scale))
    }
    readonly property real monScale: {
        const mon = Hyprland.focusedMonitor
        return mon && mon.scale ? mon.scale : 1.5
    }
    readonly property string runDir: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    readonly property int toplevelCount: Hyprland.toplevels && Hyprland.toplevels.values ? Hyprland.toplevels.values.length : 0
    readonly property bool motionAnimRunning: motionAnim.running

    function normAddr(value) {
        const raw = String(value || "").toLowerCase()
        if (!raw)
            return ""
        return raw.indexOf("0x") === 0 ? raw : ("0x" + raw)
    }

    function sameAddr(a, b) {
        return normAddr(a) !== "" && normAddr(a) === normAddr(b)
    }

    function indexOf(id) {
        const want = Number(id)
        for (let i = 0; i < workspaces.length; i++) {
            if (Number(workspaces[i]) === want)
                return i
        }
        return 0
    }

    function rowHeight() {
        const settledH = cardSize(0).h + cardPad() + 96
        return monH + (settledH - monH) * motion
    }

    function pitch() {
        return rowHeight() + gap
    }

    function scrollFor(index) {
        const h = rowHeight()
        return index * (h + gap) - (root.height - h) / 2
    }

    function clampScroll(value) {
        if (!workspaces.length)
            return 0
        const first = scrollFor(0)
        const last = scrollFor(workspaces.length - 1)
        return Math.min(Math.max(first, last), Math.max(Math.min(first, last), value))
    }

    function nearestIndex() {
        let best = 0
        let dist = Infinity
        for (let i = 0; i < workspaces.length; i++) {
            const d = Math.abs(scroll - scrollFor(i))
            if (d < dist) {
                dist = d
                best = i
            }
        }
        return best
    }

    function ipcOf(top) {
        return top && top.lastIpcObject ? top.lastIpcObject : ({})
    }

    function layoutOf(top) {
        if (!top)
            return null
        return layoutWindows[normAddr(top.address)] || frozenWindows[normAddr(top.address)] || null
    }

    function frozenOf(top) {
        if (!top)
            return null
        return frozenWindows[normAddr(top.address)] || layoutWindows[normAddr(top.address)] || null
    }

    function stableOf(top) {
        const ipc = ipcOf(top)
        if (ipc.stableId)
            return String(ipc.stableId)
        const lay = layoutOf(top)
        return lay && lay.stableId ? String(lay.stableId) : ""
    }

    function thumbFor(top) {
        const sid = stableOf(top)
        if (!sid)
            return ""
        return "file://" + runDir + "/qs-overview/" + sid + ".jpg?v=" + thumbStamp
    }

    function workspaceId(top) {
        if (top && top.workspace && top.workspace.id)
            return Number(top.workspace.id)
        const ipc = ipcOf(top)
        if (ipc.workspace && ipc.workspace.id)
            return Number(ipc.workspace.id)
        const frozen = frozenOf(top)
        if (frozen && frozen.ws)
            return Number(frozen.ws)
        return 0
    }

    function toplevelList() {
        const model = Hyprland.toplevels
        if (!model || !model.values)
            return []
        const out = []
        for (let i = 0; i < model.values.length; i++) {
            if (model.values[i])
                out.push(model.values[i])
        }
        return out
    }

    function windowClass(top) {
        const ipc = ipcOf(top)
        const lay = layoutOf(top)
        return String((ipc && ipc.class) || (lay && lay.class) || (top && top.class) || "").toLowerCase()
    }

    function liveWindow(top) {
        if (!top)
            return false
        const ipc = ipcOf(top)
        if (ipc.hidden === true || ipc.mapped === false)
            return false
        if (!workspaceId(top))
            return false
        const addr = normAddr(top.address)
        if (addr && layoutWindows[addr])
            return true
        if (ipc.mapped === true)
            return true
        // Windows on another workspace often have no fresh IPC map flag.
        // A real client still has a Wayland handle. Closed handles do not.
        return !!top.wayland
    }

    function skipWindow(top) {
        const cls = windowClass(top)
        if (cls.indexOf("xdg-desktop-portal") === 0 || cls === "rofi" || cls === "gjs")
            return true
        return !liveWindow(top)
    }

    readonly property var layoutMemo: ({ windows: ({}), rows: ({}), key: "" })

    function rebuildWindowCache() {
        const next = {}
        const list = toplevelList()
        for (let i = 0; i < list.length; i++) {
            const top = list[i]
            if (!top || skipWindow(top))
                continue
            const ws = String(workspaceId(top) || 0)
            if (!next[ws])
                next[ws] = []
            next[ws].push(top)
        }
        const keys = Object.keys(next)
        for (let i = 0; i < keys.length; i++) {
            next[keys[i]].sort((a, b) => {
                const aa = frozenOf(a) || ipcOf(a)
                const bb = frozenOf(b) || ipcOf(b)
                const ax = aa.x !== undefined ? aa.x : (aa.at ? aa.at[0] : 0)
                const bx = bb.x !== undefined ? bb.x : (bb.at ? bb.at[0] : 0)
                if (ax !== bx)
                    return ax - bx
                const ay = aa.y !== undefined ? aa.y : (aa.at ? aa.at[1] : 0)
                const by = bb.y !== undefined ? bb.y : (bb.at ? bb.at[1] : 0)
                return ay - by
            })
        }
        layoutMemo.windows = next
        layoutMemo.key = ""
        layoutMemo.rows = {}
        if (cacheSignature(windowCache) === cacheSignature(next))
            return
        windowCache = next
    }

    function cacheSignature(cache) {
        const keys = Object.keys(cache || {}).sort()
        const parts = []
        for (let i = 0; i < keys.length; i++) {
            const list = cache[keys[i]] || []
            const addrs = []
            for (let j = 0; j < list.length; j++)
                addrs.push(normAddr(list[j] && list[j].address))
            parts.push(keys[i] + ":" + addrs.join(","))
        }
        return parts.join("|")
    }

    function windowsOn(ws) {
        const cached = windowCache[String(Number(ws))]
        if (cached)
            return cached
        return []
    }

    function collectWorkspaces() {
        const ids = []
        const list = toplevelList()
        for (let i = 0; i < list.length; i++) {
            if (!list[i] || skipWindow(list[i]))
                continue
            const id = workspaceId(list[i])
            if (id && ids.indexOf(id) < 0)
                ids.push(id)
        }
        if (ids.indexOf(openedWs) < 0)
            ids.push(openedWs)
        ids.sort((a, b) => a - b)
        return ids.length ? ids : [openedWs]
    }

    function refreshGroups() {
        if (!shown)
            return
        if (motionAnim.running || closing)
            return
        rebuildWindowCache()
        const next = collectWorkspaces()
        let same = next.length === workspaces.length
        if (same) {
            for (let i = 0; i < next.length; i++) {
                if (Number(next[i]) !== Number(workspaces[i])) {
                    same = false
                    break
                }
            }
        }
        if (!same && !motionAnim.running)
            workspaces = next
        recacheCardSize()
        const live = allWindows()
        if (!selected || !live.find(top => sameAddr(top.address, selected)))
            pickDefault()
        if (!userMoved && !closing && !motionAnim.running)
            syncScroll()
        if (!userHMoved && !closing && !motionAnim.running)
            syncHScroll()
    }

    function allWindows() {
        const list = []
        for (let i = 0; i < workspaces.length; i++)
            windowsOn(workspaces[i]).forEach(top => list.push(top))
        return list
    }

    function readLayout(raw) {
        try {
            const data = JSON.parse(String(raw || ""))
            const next = {}
            const wins = data.windows || []
            for (let i = 0; i < wins.length; i++) {
                const item = wins[i]
                if (item && item.address)
                    next[normAddr(item.address)] = item
            }
            layoutWindows = next
            if (!(shown && (motionAnim.running || closing)))
                thumbStamp = Date.now()
            if (shown && !closing && !motionAnim.running)
                refreshGroups()
            if (shown && !closing && motion < 0.04 && veil > 0.5)
                freezeGeometry()
        } catch (err) {
        }
    }

    function freezeGeometry() {
        const next = {}
        const list = toplevelList()
        for (let i = 0; i < list.length; i++) {
            const top = list[i]
            const addr = normAddr(top.address)
            if (!addr)
                continue
            const ipc = ipcOf(top)
            const lay = layoutWindows[addr] || null
            next[addr] = {
                address: addr,
                ws: workspaceId(top) || (lay && lay.ws) || 0,
                x: ipc.at ? ipc.at[0] : (lay && lay.x !== undefined ? lay.x : 0),
                y: ipc.at ? ipc.at[1] : (lay && lay.y !== undefined ? lay.y : 0),
                w: ipc.size ? ipc.size[0] : (lay && lay.w !== undefined ? lay.w : 100),
                h: ipc.size ? ipc.size[1] : (lay && lay.h !== undefined ? lay.h : 80),
                fullscreen: ipc.fullscreen != null ? ipc.fullscreen : (lay ? lay.fullscreen : 0),
                floating: ipc.floating != null ? !!ipc.floating : !!(lay && lay.floating),
                stableId: ipc.stableId || (lay && lay.stableId) || "",
                class: ipc.class || (lay && lay.class) || ""
            }
        }
        const keys = Object.keys(layoutWindows)
        for (let i = 0; i < keys.length; i++) {
            if (!next[keys[i]])
                next[keys[i]] = layoutWindows[keys[i]]
        }
        frozenWindows = next
    }

    function desktopRect(top) {
        const frozen = frozenOf(top)
        if (frozen) {
            if (Number(frozen.fullscreen || 0) !== 0)
                return { x: 0, y: 0, w: monW, h: monH }
            return {
                x: frozen.x !== undefined ? frozen.x : 0,
                y: frozen.y !== undefined ? frozen.y : 0,
                w: Math.max(18, frozen.w !== undefined ? frozen.w : 100),
                h: Math.max(14, frozen.h !== undefined ? frozen.h : 80)
            }
        }
        const ipc = ipcOf(top)
        const full = (ipc.fullscreen || 0) !== 0
        if (full)
            return { x: 0, y: 0, w: monW, h: monH }
        return {
            x: ipc.at ? ipc.at[0] : 0,
            y: ipc.at ? ipc.at[1] : 0,
            w: Math.max(18, ipc.size ? ipc.size[0] : 100),
            h: Math.max(14, ipc.size ? ipc.size[1] : 80)
        }
    }

    function cardGap() {
        return 18
    }

    // The corner shader starts covering at radius - 1.15, so the window
    // rectangle has to sit inside that fade or the menu bar gets clipped.
    function cornerInset(radius) {
        const r = Math.max(0, radius)
        const safe = Math.max(1, r - 2.4)
        return Math.max(0, r - safe / Math.SQRT2 + 1)
    }

    function cardMargin() {
        return 14
    }

    function cardPad() {
        return cardMargin() * 2
    }

    property var cachedCardSize: ({ w: 320, h: 200 })

    function recacheCardSize() {
        const gapX = cardGap()
        const pad = cardPad()
        const cols = 3
        const viewW = root.width > 200 ? root.width : monW
        const viewH = root.height > 200 ? root.height : monH
        const areaW = Math.max(120, viewW - 48)
        // One shared card size for every window. Monitor aspect keeps the
        // cards the same shape even when the open apps are mixed sizes.
        const aspect = monW / Math.max(1, monH)
        let outerW = (areaW - gapX * (cols - 1)) / cols
        let w = Math.max(80, outerW - pad)
        let h = w / Math.max(0.01, aspect)
        const maxH = Math.max(80, viewH * 0.46)
        if (h > maxH) {
            h = maxH
            w = h * aspect
        }
        cachedCardSize = { w: w, h: h }
    }

    function cardSize(rowH) {
        return cachedCardSize
    }

    function windowAspect(top) {
        const ipc = ipcOf(top)
        if (ipc && ipc.size && ipc.size[1] > 0)
            return ipc.size[0] / ipc.size[1]
        const frozen = frozenOf(top)
        if (frozen && frozen.w > 0 && frozen.h > 0)
            return frozen.w / frozen.h
        return monW / Math.max(1, monH)
    }

    // Scale the whole window into the shared overview box. The card is the
    // window itself, so nothing is cropped and no filler is drawn around it.
    function fittedCardSize(top) {
        const slot = cardSize(0)
        const aspect = windowAspect(top)
        let w = slot.w
        let h = w / Math.max(0.01, aspect)
        if (h > slot.h) {
            h = slot.h
            w = h * aspect
        }
        return { w: w, h: h }
    }

    function rowMetrics(ws, rowH) {
        const wins = windowsOn(ws)
        const pad = cardPad()
        const size = cardSize(rowH)
        const width = size.w + pad
        const h = size.h + pad
        const widths = []
        let total = 0
        for (let i = 0; i < wins.length; i++) {
            widths.push(width)
            total += width
        }
        if (wins.length > 1)
            total += (wins.length - 1) * cardGap()
        return { wins: wins, widths: widths, total: total, h: h }
    }

    function rowContentWidth(ws, rowH) {
        return rowMetrics(ws, rowH).total
    }

    function rowFits(ws, rowH) {
        return rowContentWidth(ws, rowH) <= root.width - 48
    }

    function clampHScroll(ws, value, rowH) {
        const metrics = rowMetrics(ws, rowH)
        const n = metrics.wins.length
        if (n <= 1 || rowFits(ws, rowH))
            return 0
        const margin = 24
        const minOff = -margin
        const maxOff = Math.max(minOff, metrics.total - root.width + margin)
        return Math.max(minOff, Math.min(maxOff, value))
    }

    function selectedIndexOn(ws) {
        const wins = windowsOn(ws)
        const anchor = rowAnchor || selected
        let index = wins.findIndex(top => sameAddr(top.address, anchor))
        if (index < 0)
            index = wins.findIndex(top => sameAddr(top.address, selected))
        return index < 0 ? 0 : index
    }

    function cardLeft(metrics, index) {
        let x = 0
        for (let i = 0; i < index; i++)
            x += (metrics.widths[i] || 0) + cardGap()
        return x
    }

    function hScrollForSelected(ws, rowH) {
        if (rowFits(ws, rowH))
            return 0
        const metrics = rowMetrics(ws, rowH)
        const n = metrics.wins.length
        if (!n)
            return 0
        const index = Math.max(0, Math.min(n - 1, selectedIndexOn(ws)))
        const margin = 24
        const avail = Math.max(80, root.width - margin * 2)
        let lo = index
        let hi = index
        let span = metrics.widths[index] || 0
        while (true) {
            const canLeft = lo > 0 && span + cardGap() + (metrics.widths[lo - 1] || 0) <= avail
            const canRight = hi < n - 1 && span + cardGap() + (metrics.widths[hi + 1] || 0) <= avail
            if (!canLeft && !canRight)
                break
            if (canLeft && (!canRight || (index - lo) <= (hi - index))) {
                lo -= 1
                span += cardGap() + (metrics.widths[lo] || 0)
            } else {
                hi += 1
                span += cardGap() + (metrics.widths[hi] || 0)
            }
        }
        const left = cardLeft(metrics, lo)
        const start = span <= avail ? (root.width - span) / 2 : margin
        return left - start
    }

    function activeHScroll(ws, rowH) {
        // Keep the row where the user left it while closing, so the zoom
        // starts from the card they chose instead of jumping to another app.
        if (closing && Number(ws) === Number(focusWs))
            return clampHScroll(ws, hScroll, rowH)
        if (Number(ws) !== Number(focusWs) || motion < 0.98 || !userHMoved)
            return hScrollForSelected(ws, rowH)
        return clampHScroll(ws, hScroll, rowH)
    }

    function packedRow(ws, rowH) {
        const key = [scroll.toFixed(1), hScroll.toFixed(1), focusWs, width, height, closing ? 1 : 0, userHMoved ? 1 : 0, rowH.toFixed(1), selected, rowAnchor, pendingFocus && pendingFocus.address ? pendingFocus.address : ""].join(":")
        if (layoutMemo.key !== key) {
            layoutMemo.rows = {}
            layoutMemo.key = key
        }
        const id = String(ws)
        if (!layoutMemo.rows[id]) {
            const wins = windowsOn(ws)
            layoutMemo.rows[id] = { wins: wins, rects: packRow(wins, rowH, ws) }
        }
        return layoutMemo.rows[id]
    }

    function packRow(wins, rowH, ws) {
        const n = wins.length
        const rects = []
        if (!n)
            return rects
        const metrics = rowMetrics(ws, rowH)
        const gapX = cardGap()
        const y = (rowH - metrics.h) / 2
        let x = metrics.total <= root.width - 48 ? (root.width - metrics.total) / 2 : (-activeHScroll(ws, rowH))
        for (let i = 0; i < n; i++) {
            const width = metrics.widths[i] || cardSize(rowH).w
            rects.push({ x: x, y: y, w: width, h: metrics.h })
            x += width + gapX
        }
        return rects
    }

    function rowScreenY(ws) {
        return indexOf(ws) * (rowHeight() + gap) - scroll
    }

    function startRect(top, ws) {
        const start = desktopRect(top)
        const base = closing && pendingFocus && pendingFocus.ws ? pendingFocus.ws : openedWs
        const dy = (indexOf(ws) - indexOf(base)) * monH
        return { x: start.x, y: start.y + dy, w: start.w, h: start.h }
    }

    function closeFocusAddress() {
        if (pendingFocus && pendingFocus.address)
            return pendingFocus.address
        if (pendingFocus && pendingFocus.ws && Number(pendingFocus.ws) !== Number(openedWs)) {
            const list = windowsOn(pendingFocus.ws)
            const focused = list.find(top => top.activated) || list[0]
            return focused ? focused.address : ""
        }
        return openedAddress
    }

    function overviewRect(top, ws, rowH) {
        const packed = packedRow(ws, rowH)
        const wins = packed.wins
        let index = wins.findIndex(item => sameAddr(item.address, top.address))
        if (index < 0)
            index = 0
        const start = startRect(top, ws)
        const local = (packed.rects && packed.rects[index]) || { x: start.x, y: 0, w: start.w, h: start.h }
        const fit = fittedCardSize(top)
        const scale = local.w > 1 ? Math.min(1, local.w / Math.max(1, cardSize(0).w + cardPad())) : 1
        const margin = cardMargin() * scale
        const fitW = fit.w * scale
        const fitH = fit.h * scale
        return {
            x: local.x + (local.w - fitW) / 2 - margin,
            y: rowScreenY(ws) + local.y + (local.h - fitH) / 2 - margin,
            w: fitW + margin * 2,
            h: fitH + margin * 2
        }
    }

    function windowRect(top, ws, rowH) {
        const start = startRect(top, ws)
        const end = overviewRect(top, ws, rowH)
        // Close zooms only the chosen window back to its desktop place.
        // Other cards stay in the overview and fade, so the exit cannot
        // travel toward a different app and then snap to the focused one.
        if (closing) {
            const focusAddr = closeFocusAddress()
            if (focusAddr && !sameAddr(top.address, focusAddr))
                return end
        }
        const t = motion
        return {
            x: start.x + (end.x - start.x) * t,
            y: start.y + (end.y - start.y) * t,
            w: start.w + (end.w - start.w) * t,
            h: start.h + (end.h - start.h) * t
        }
    }

    function windowOpacity(ws) {
        if (closing) {
            const target = pendingFocus && pendingFocus.ws ? pendingFocus.ws : focusWs
            if (Number(ws) === Number(target))
                return 1
            return Math.max(0, motion)
        }
        if (motionAnim.running)
            return Number(ws) === Number(openedWs) ? 1 : 0
        return Number(ws) === Number(openedWs) ? 1 : Math.max(0, sideReveal)
    }

    function cardOpacity(top, ws) {
        if (!closing)
            return 1
        const focusAddr = closeFocusAddress()
        if (focusAddr && sameAddr(top.address, focusAddr))
            return 1
        if (focusAddr)
            return Math.max(0, motion)
        return 1
    }

    function cardFullyOnScreen(rect) {
        return rect.x >= 6 && rect.x + rect.w <= root.width - 6
    }

    function cardShown(top, ws, rect) {
        return rect.x < root.width + 24 && rect.x + rect.w > -24 && rect.y < root.height + 24 && rect.y + rect.h > -24
    }

    function wallpaperStill(path) {
        const raw = String(path || "").trim()
        if (!raw)
            return ""
        const lower = raw.toLowerCase()
        if (lower.endsWith(".mp4") || lower.endsWith(".webm") || lower.endsWith(".mkv") || lower.endsWith(".mov") || lower.endsWith(".gif")) {
            const slash = raw.lastIndexOf("/")
            const dir = slash >= 0 ? raw.slice(0, slash) : ""
            const file = slash >= 0 ? raw.slice(slash + 1) : raw
            const stem = file.replace(/\.[^.]+$/, "")
            return dir + "/preview-" + stem + ".jpg"
        }
        return raw
    }

    function reloadWallpaper() {
        wallpaperStamp = Date.now()
        wallpaperView.reload()
    }

    function pickDefault() {
        const list = windowsOn(openedWs)
        const focused = list.find(top => top.activated) || list[0]
        selected = focused ? focused.address : ""
        rowAnchor = selected
    }

    function reloadScreen() {
        thumbStamp = Date.now()
        screenReady = false
        screenSource = ""
        screenSource = "file://" + runDir + "/qs-overview/screen.jpg?v=" + thumbStamp
    }

    function previewsReady() {
        const list = windowsOn(openedWs)
        if (!list.length)
            return true
        for (let i = 0; i < list.length; i++) {
            if (!stableOf(list[i]))
                return false
        }
        return true
    }

    function syncScroll() {
        if (!shown)
            return
        if (closing)
            return
        if (userMoved)
            return
        const id = focusWs || openedWs
        const next = clampScroll(scrollFor(indexOf(id)))
        if (Math.abs(scroll - next) < 0.2 && Math.abs(scrollTo - next) < 0.2)
            return
        scroll = next
        scrollTo = next
    }

    function syncHScroll() {
        if (!shown || closing || userHMoved)
            return
        const next = hScrollForSelected(focusWs, rowHeight())
        if (Math.abs(hScroll - next) < 0.2 && Math.abs(hScrollTo - next) < 0.2)
            return
        hScroll = next
        hScrollTo = next
    }

    function stopHScroll() {
        hScrollAnim.stop()
    }

    function scrollHToSelected() {
        const next = hScrollForSelected(focusWs, rowHeight())
        hScrollTo = next
        hScrollAnim.stop()
        hScrollAnim.to = next
        hScrollAnim.duration = 180
        hScrollAnim.easing.type = Easing.InOutCubic
        hScrollAnim.start()
    }

    function nearestHIndex() {
        const wins = windowsOn(focusWs)
        if (!wins.length)
            return 0
        const rowH = rowHeight()
        const packed = packedRow(focusWs, rowH).rects
        let best = 0
        let dist = Infinity
        const mid = root.width / 2
        for (let i = 0; i < packed.length; i++) {
            const d = Math.abs(packed[i].x + packed[i].w / 2 - mid)
            if (d < dist) {
                dist = d
                best = i
            }
        }
        return best
    }

    function snapH() {
        const wins = windowsOn(focusWs)
        if (!wins.length)
            return
        const i = nearestHIndex()
        selected = wins[i].address
        rowAnchor = selected
        userHMoved = false
        scrollHToSelected()
    }

    function refreshThumbs() {
        if (!thumbCapture.running)
            thumbCapture.running = true
    }

    function openOverview() {
        closing = false
        // Capture the current windows immediately so the zoom does not start
        // from stale disk thumbnails, then freeze those frames while moving.
        livePreview = true
        // Keep the real windows visible until the cards have painted.
        coverDesktop = false
        sideReveal = 0
        primed = true
        userMoved = false
        userHMoved = false
        wheelHAcc = 0
        pendingFocus = null
        snapTimer.stop()
        restoreTimer.stop()
        restoreTimer2.stop()
        hideTimer.stop()
        hideWait.stop()
        hideWait.after = null
        hideTimer.after = null
        restoreTimer.after = null
        restoreTimer2.after = null
        openHold.stop()
        previewDelay.stop()
        zoomHold.stop()
        zoomPaint.stop()
        veilAnim.stop()
        motionAnim.stop()
        sideRevealAnim.stop()
        scrollAnim.stop()
        hScrollAnim.stop()
        openedWs = Hyprland.focusedWorkspace ? Number(Hyprland.focusedWorkspace.id) : 1
        focusWs = openedWs
        freezeGeometry()
        rebuildWindowCache()
        workspaces = collectWorkspaces()
        recacheCardSize()
        motion = 0
        veil = 0
        scroll = scrollFor(indexOf(openedWs))
        scrollTo = scroll
        hScroll = 0
        hScrollTo = 0
        pickDefault()
        syncHScroll()
        openedAddress = selected
        keyboardLock = false
        lockX = -1
        lockY = -1
        thumbStamp = Date.now()
        groupRetry.restart()
        keys.forceActiveFocus()
        wallSrc.scheduleUpdate()
        zoomHold.restart()
    }

    function beginZoom() {
        if (!shown || closing)
            return
        motionAnim.stop()
        motionAnim.to = 1
        motionAnim.duration = 250
        motionAnim.easing.type = Easing.InOutCubic
        motionAnim.start()
    }

    function snapTo(index) {
        if (!workspaces.length)
            return
        const i = Math.max(0, Math.min(workspaces.length - 1, index))
        focusWs = workspaces[i]
        scrollTo = clampScroll(scrollFor(i))
        scrollAnim.to = scrollTo
        scrollAnim.duration = 180
        scrollAnim.easing.type = Easing.InOutCubic
        scrollAnim.start()
        const list = windowsOn(focusWs)
        if (list.length && !list.find(top => sameAddr(top.address, selected)))
            selected = list[0].address
        if (list.length)
            rowAnchor = selected
        userHMoved = false
        scrollHToSelected()
    }

    function resolveFocus(after) {
        const next = after || { ws: userMoved ? workspaces[nearestIndex()] : openedWs }
        if (next.address) {
            const list = toplevelList()
            for (let i = 0; i < list.length; i++) {
                if (sameAddr(list[i].address, next.address)) {
                    const ws = workspaceId(list[i])
                    if (ws)
                        next.ws = ws
                    const frozen = frozenOf(list[i])
                    if (frozen)
                        next.floating = !!frozen.floating
                    break
                }
            }
        }
        if (!next.ws)
            next.ws = focusWs || openedWs
        next.ws = Number(next.ws)
        return next
    }

    function closeOverview(after) {
        if (!shown || closing)
            return
        closing = true
        // Keep the last captured frames on screen. Falling back to disk
        // thumbnails is what made the exit zoom hitch and then snap.
        livePreview = true
        coverDesktop = true
        sideReveal = 0
        sideRevealAnim.stop()
        previewDelay.stop()
        zoomHold.stop()
        zoomPaint.stop()
        primed = true
        veil = 0
        freezeGeometry()
        if (!Object.keys(windowCache).length)
            rebuildWindowCache()
        openHold.stop()
        veilAnim.stop()
        closeWatch.restart()
        pendingFocus = resolveFocus(after)
        if (after && after.address && pendingFocus.address)
            Hyprland.dispatch("(function() raiseFullscreen(\"address:" + hexAddress(pendingFocus.address) + "\") end)")
        const ws = pendingFocus.ws || openedWs
        focusWs = ws
        if (!pendingFocus.address && Number(ws) === Number(openedWs) && openedAddress)
            pendingFocus.address = openedAddress
        if (pendingFocus.address) {
            selected = pendingFocus.address
            rowAnchor = selected
        }
        if (workspaces.indexOf(ws) < 0) {
            const next = workspaces.slice()
            next.push(ws)
            next.sort((a, b) => a - b)
            workspaces = next
        }
        userMoved = false
        userHMoved = false
        closeFromScroll = scroll
        closeToScroll = clampScroll(scrollFor(indexOf(ws)))
        scrollAnim.stop()
        hScrollAnim.stop()
        syncHScroll()
        motionAnim.stop()
        motionAnim.to = 0
        motionAnim.duration = 250
        motionAnim.easing.type = Easing.InOutCubic
        motionAnim.start()
        if (motion < 0.02)
            finishClose()
    }

    function hexAddress(value) {
        const raw = String(value || "")
        if (!raw)
            return ""
        return raw.indexOf("0x") === 0 ? raw : ("0x" + raw)
    }

    function raiseAddress(address) {
        const addr = hexAddress(address)
        if (!addr)
            return
        Hyprland.dispatch("hl.dsp.focus({ window = \"address:" + addr + "\" })")
        Hyprland.dispatch("hl.dsp.window.bring_to_top()")
    }

    function restoreFocus(after) {
        if (after && after.address) {
            raiseAddress(after.address)
            return
        }
        const ws = (after && after.ws) ? after.ws : openedWs
        Hyprland.dispatch("hl.dsp.focus({ workspace = " + ws + " })")
        if (Number(ws) === Number(openedWs) && openedAddress)
            raiseAddress(openedAddress)
    }

    function cardStack(top) {
        const want = (closing && pendingFocus && pendingFocus.address) ? pendingFocus.address : selected
        if (sameAddr(top.address, want))
            return 40
        if (top.activated)
            return 20
        return 1
    }

    function finishClose() {
        if (!shown)
            return
        const after = pendingFocus
        const current = Hyprland.focusedWorkspace ? Number(Hyprland.focusedWorkspace.id) : 0
        const want = after && after.ws ? Number(after.ws) : current
        closeWatch.stop()
        // Focus the chosen window before the overlay drops. Same-workspace
        // closes used to unmap first, and Hyprland then put the old window back.
        restoreFocus(after)
        if (!want || want === current) {
            hideOverlay()
            return
        }
        hideWait.after = after
        hideWait.ticks = 0
        hideWait.restart()
    }

    function hideOverlay() {
        const pending = pendingFocus || hideWait.after || hideTimer.after
        const after = pending ? {
            ws: pending.ws,
            address: pending.address ? String(pending.address) : "",
            floating: !!pending.floating
        } : null
        pendingFocus = null
        hideWait.after = null
        hideTimer.after = null
        shown = false
        closing = false
        veil = 0
        motion = 0
        hScroll = 0
        hScrollTo = 0
        userHMoved = false
        livePreview = false
        coverDesktop = false
        sideReveal = 0
        primed = true
        screenReady = false
        hideTimer.stop()
        hideWait.stop()
        if (ShellState.open === "overview")
            ShellState.hidePanels()
        // Unmap first. Hyprland can restack when the overlay releases focus.
        restoreFocus(after)
        restoreTimer.after = after
        restoreTimer.restart()
        restoreTimer2.after = after
        restoreTimer2.restart()
        thumbRefresh.restart()
    }
    Timer {
        id: thumbRefresh
        interval: 80
        onTriggered: root.refreshThumbs()
    }

    function focusWorkspace(id) {
        closeOverview({ ws: Number(id) })
    }

    function outlinedWindow() {
        const list = allWindows()
        for (let i = 0; i < list.length; i++) {
            if (list[i] && sameAddr(list[i].address, selected))
                return list[i]
        }
        return null
    }

    function selectAddress(address, ws) {
        if (!address)
            return
        selected = address
        rowAnchor = address
        if (ws)
            focusWs = Number(ws)
    }

    function hoverSelect(top, ws, area, mouse) {
        if (!top || !shown || closing || motionAnimRunning || motion < 0.95)
            return
        if (keyboardLock) {
            if (!area || !mouse)
                return
            const point = area.mapToItem(stage, mouse.x, mouse.y)
            if (lockX < 0) {
                lockX = point.x
                lockY = point.y
                return
            }
            const dx = point.x - lockX
            const dy = point.y - lockY
            if (dx * dx + dy * dy < 144)
                return
            keyboardLock = false
        }
        selectAddress(top.address, ws)
    }

    function focusOutlined() {
        const top = outlinedWindow()
        if (top)
            focusWindow(top)
        else
            closeOverview()
    }

    function focusWindow(top) {
        if (!top)
            return
        const ipc = ipcOf(top)
        const frozen = frozenOf(top)
        selectAddress(top.address, workspaceId(top) || focusWs || openedWs)
        closeOverview({
            ws: workspaceId(top) || focusWs || openedWs,
            address: top.address,
            floating: frozen ? !!frozen.floating : !!ipc.floating
        })
    }

    function handleHWheel(event) {
        const pixelX = event.pixelDelta ? event.pixelDelta.x : 0
        const pixelY = event.pixelDelta ? event.pixelDelta.y : 0
        const angleX = event.angleDelta ? event.angleDelta.x : 0
        const angleY = event.angleDelta ? event.angleDelta.y : 0
        const shift = event.modifiers & Qt.ShiftModifier
        let dx = 0
        let smooth = false
        if (angleX)
            dx = -angleX / 120 * (cardSize(rowHeight()).w + cardGap())
        else if (angleY)
            dx = -angleY / 120 * (cardSize(rowHeight()).w + cardGap())
        else if (pixelX) {
            dx = -pixelX * 6.2
            smooth = true
        } else if (pixelY) {
            dx = -pixelY * 6.2
            smooth = true
        }
        if (!dx)
            return false
        if (!rowFits(focusWs, rowHeight())) {
            userHMoved = true
            userMoved = true
            hScrollAnim.stop()
            if (smooth) {
                hScroll = clampHScroll(focusWs, hScroll + dx, rowHeight())
                hScrollTo = hScroll
                hSnapTimer.restart()
            } else {
                moveRow(dx > 0 ? 1 : -1)
            }
            return true
        }
        wheelHAcc += dx
        if (Math.abs(wheelHAcc) >= 40) {
            moveRow(wheelHAcc > 0 ? 1 : -1)
            wheelHAcc = 0
        }
        return true
    }

    function handleWheel(event) {
        if (root.closing || !root.shown || root.motion < 0.85)
            return
        event.accepted = true
        const pixelY = event.pixelDelta ? event.pixelDelta.y : 0
        const pixelX = event.pixelDelta ? event.pixelDelta.x : 0
        const angleY = event.angleDelta ? event.angleDelta.y : 0
        const angleX = event.angleDelta ? event.angleDelta.x : 0
        const shift = event.modifiers & Qt.ShiftModifier
        if (shift || Math.abs(angleX) > Math.abs(angleY) || Math.abs(pixelX) > Math.abs(pixelY) || !root.rowFits(root.focusWs, root.rowHeight())) {
            if (root.handleHWheel(event))
                return
        }
        const angle = angleY
        const pixelDelta = pixelY
        let dy = 0
        let smooth = false
        if (angle) {
            dy = angle / 120 * root.pitch()
        } else if (pixelDelta) {
            dy = pixelDelta * 6.2
            smooth = true
        }
        if (!dy)
            return
        root.userMoved = true
        scrollAnim.stop()
        if (smooth) {
            root.scroll = root.clampScroll(root.scroll - dy)
            root.scrollTo = root.scroll
        } else {
            root.scrollTo = root.clampScroll(root.scroll - dy)
            scrollAnim.to = root.scrollTo
            scrollAnim.duration = 140
            scrollAnim.easing.type = Easing.OutCubic
            scrollAnim.start()
        }
        snapTimer.restart()
    }

    function moveSel(delta) {
        const list = allWindows()
        if (!list.length)
            return
        userMoved = true
        let index = list.findIndex(top => sameAddr(top.address, selected))
        if (index < 0)
            index = 0
        const next = list[(index + delta + list.length) % list.length]
        keyboardLock = true
        lockX = -1
        lockY = -1
        selected = next.address
        rowAnchor = selected
        snapTo(indexOf(workspaceId(next) || openedWs))
    }

    function moveRow(delta) {
        const row = windowsOn(focusWs)
        if (row.length > 1) {
            let index = row.findIndex(top => sameAddr(top.address, selected))
            if (index < 0)
                index = 0
            const next = row[Math.max(0, Math.min(row.length - 1, index + delta))]
            keyboardLock = true
            lockX = -1
            lockY = -1
            selected = next.address
            rowAnchor = selected
            userHMoved = false
            scrollHToSelected()
            return
        }
        moveSel(delta)
    }

    onMotionChanged: {
        if (!shown)
            return
        if (closing) {
            const p = 1 - motion
            scroll = closeFromScroll + (closeToScroll - closeFromScroll) * p
            scrollTo = scroll
            return
        }
        if (!userMoved)
            syncScroll()
        if (!userHMoved && !motionAnim.running)
            syncHScroll()
    }
    onToplevelCountChanged: refreshGroups()

    Connections {
        target: ShellState
        function onOpenChanged() {
            if (ShellState.open === "overview") {
                shown = true
                return
            }
            if (shown && !closing) {
                if (ShellState.panelCancel)
                    closeOverview()
                else
                    focusOutlined()
            }
        }
    }

    onShownChanged: {
        if (shown)
            openOverview()
    }

    FileView {
        id: wallpaperView
        path: Theme.home + "/.config/wallpapers/.current"
        watchChanges: true
            onLoadedChanged: if (loaded) root.wallpaper = root.wallpaperStill(text().trim())
        onFileChanged: {
            reload()
            wallSrc.scheduleUpdate()
        }
        Component.onCompleted: {
            if (loaded)
                root.wallpaper = root.wallpaperStill(text().trim())
        }
    }

    Process {
        id: thumbCapture
        command: ["python3", Theme.home + "/.config/quickshell/scripts/overview-capture.py"]
    }

    Component.onCompleted: {
        root.primed = true
        root.rebuildWindowCache()
        root.recacheCardSize()
        root.refreshThumbs()
    }

    FileView {
        path: root.runDir + "/qs-overview/layout.json"
        watchChanges: true
        onLoadedChanged: if (loaded) root.readLayout(text())
        onFileChanged: {
            reload()
            if (loaded)
                root.readLayout(text())
        }
        Component.onCompleted: {
            if (loaded)
                root.readLayout(text())
        }
    }

    Item {
        id: stage
        anchors.fill: parent

        Image {
            id: wallImage
            anchors.fill: parent
            source: root.wallpaper ? ("file://" + root.wallpaper + "?v=" + root.wallpaperStamp) : ""
            fillMode: Image.PreserveAspectCrop
            cache: true
            asynchronous: false
            // Stay transparent at the start so the real windows remain visible
            // until the cards have painted. Cover the desktop on the same
            // frame the zoom begins, after the wallpaper texture is ready.
            opacity: (!root.shown) ? 0 : ((root.closing || root.coverDesktop || root.motion > 0.001) ? 1 : 0)
        }

        ShaderEffectSource {
            id: wallSrc
            width: stage.width
            height: stage.height
            sourceItem: wallImage
            live: false
            hideSource: false
            smooth: true
            visible: false
        }

        Repeater {
            model: root.workspaces
            delegate: Item {
                id: desk
                readonly property int ws: modelData
                width: root.width
                height: root.rowHeight()
                x: 0
                y: root.rowScreenY(ws)
                opacity: root.windowOpacity(ws)
                visible: opacity > 0.01 && y + height > -64 && y < root.height + 64

                Repeater {
                    model: root.windowCache[String(desk.ws)] || []
                    delegate: Item {
                        id: win
                        required property var modelData
                        readonly property var ipc: root.ipcOf(modelData)
                        readonly property bool onDesk: true
                        readonly property var rect: root.windowRect(modelData, desk.ws, desk.height)
                        readonly property string thumb: root.thumbFor(modelData)
                        readonly property bool showCard: onDesk && root.primed && root.cardShown(modelData, desk.ws, rect)
                        visible: showCard
                        opacity: showCard ? root.cardOpacity(modelData, desk.ws) : 0
                        z: root.cardStack(modelData)
                        x: rect.x
                        y: rect.y - desk.y
                        width: rect.w
                        height: rect.h

                        Loader {
                            anchors.fill: parent
                            active: win.onDesk
                            sourceComponent: Item {
                                id: card
                                // Match the desktop window curve, then open a little rounder.
                                readonly property real cardRadius: 14 + 6 * root.motion
                                // Keep the whole window inside the rounded card.
                                readonly property real previewInset: root.cardMargin() * root.motion
                                readonly property real screenX: win.x
                                readonly property real screenY: desk.y + win.y

                                Item {
                                    id: preview
                                    anchors.fill: parent
                                    anchors.margins: card.previewInset
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        source: win.thumb
                                        fillMode: Image.PreserveAspectFit
                                        cache: true
                                        asynchronous: true
                                        visible: !copy.copyReady || copy.sourceSize.width < 2
                                    }

                                    ScreencopyView {
                                        id: copy
                                        property bool copyReady: false
                                        onHasContentChanged: copyReady = hasContent
                                        // Show the whole window. The card is sized to this
                                        // preview, so the app is not cropped or letterboxed.
                                        readonly property real srcAspect: {
                                            if (copy.sourceSize.height > 0)
                                                return copy.sourceSize.width / copy.sourceSize.height
                                            const size = win.ipc && win.ipc.size ? win.ipc.size : null
                                            if (size && size[1] > 0)
                                                return size[0] / size[1]
                                            return parent.width / Math.max(1, parent.height)
                                        }
                                        readonly property real cardAspect: parent.width / Math.max(1, parent.height)
                                        width: srcAspect > cardAspect ? parent.width : parent.height * srcAspect
                                        height: srcAspect > cardAspect ? parent.width / Math.max(0.01, srcAspect) : parent.height
                                        x: (parent.width - width) / 2
                                        y: (parent.height - height) / 2
                                        // Capture once, then keep that frame while the cards zoom.
                                        // Recapturing or swapping back to disk thumbs is what hitched.
                                        readonly property bool capturing: root.shown && win.showCard && root.livePreview && !root.motionAnimRunning && !root.closing
                                        captureSource: (root.shown && win.showCard && (capturing || copyReady)) ? modelData.wayland : null
                                        live: false
                                        visible: copy.copyReady && copy.sourceSize.width >= 2
                                        constraintSize: Qt.size(
                                            Math.max(32, Math.round(root.cardSize(0).w * root.monScale)),
                                            Math.max(32, Math.round(root.cardSize(0).h * root.monScale))
                                        )
                                    }
                                }

                                Repeater {
                                    model: [
                                        { ox: 0, oy: 0, cx: 1, cy: 1 },
                                        { ox: 1, oy: 0, cx: 0, cy: 1 },
                                        { ox: 0, oy: 1, cx: 1, cy: 0 },
                                        { ox: 1, oy: 1, cx: 0, cy: 0 }
                                    ]
                                    delegate: ShaderEffect {
                                        required property var modelData
                                        readonly property real corner: Math.max(1, card.cardRadius)
                                        width: corner
                                        height: corner
                                        x: modelData.ox * (card.width - corner)
                                        y: modelData.oy * (card.height - corner)
                                        visible: card.cardRadius > 0.5
                                        blending: true
                                        vertexShader: "file://" + Theme.home + "/.config/quickshell/shaders/card-corner.vert.qsb"
                                        fragmentShader: "file://" + Theme.home + "/.config/quickshell/shaders/card-corner.frag.qsb"
                                        property real radius: card.cardRadius
                                        property vector2d center: Qt.vector2d(modelData.cx * corner, modelData.cy * corner)
                                        property vector2d screenPos: Qt.vector2d(card.screenX + x, card.screenY + y)
                                        property vector2d screenSize: Qt.vector2d(stage.width, stage.height)
                                        property vector2d itemSize: Qt.vector2d(width, height)
                                        property variant wall: wallSrc
                                    }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: card.cardRadius
                                    color: "transparent"
                                    border.width: root.sameAddr(win.modelData.address, root.selected) && root.motion > 0.55 ? 2 : 0
                                    border.color: Theme.color8
                                    antialiasing: true
                                }
                            }
                        }

                        MouseArea {
                            id: winMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            property real pressX: 0
                            property real pressScroll: 0
                            property bool panning: false
                            onEntered: {
                                if (!root.keyboardLock)
                                    root.hoverSelect(modelData, desk.ws, null, null)
                            }
                            onPressed: mouse => {
                                pressX = mouse.x
                                pressScroll = root.hScroll
                                panning = false
                            }
                            onPositionChanged: mouse => {
                                if (!pressed)
                                    root.hoverSelect(modelData, desk.ws, winMouse, mouse)
                                if (!pressed || !root.shown || root.closing || root.motion < 0.85)
                                    return
                                const dx = mouse.x - pressX
                                if (!panning && Math.abs(dx) > 10 && !root.rowFits(desk.ws, desk.height)) {
                                    panning = true
                                    root.focusWs = desk.ws
                                    root.userHMoved = true
                                    root.userMoved = true
                                    root.stopHScroll()
                                }
                                if (panning) {
                                    root.hScroll = root.clampHScroll(desk.ws, pressScroll - dx, desk.height)
                                    root.hScrollTo = root.hScroll
                                }
                            }
                            onReleased: {
                                if (panning)
                                    root.snapH()
                            }
                            onClicked: {
                                if (!panning) {
                                    root.keyboardLock = false
                                    root.focusWindow(modelData)
                                }
                            }
                            onWheel: wheel => root.handleWheel(wheel)
                        }
                    }
                }

                MouseArea {
                    id: deskMouse
                    anchors.fill: parent
                    z: -1
                    property real pressX: 0
                    property real pressScroll: 0
                    property bool panning: false
                    onPressed: mouse => {
                        pressX = mouse.x
                        pressScroll = root.hScroll
                        panning = false
                    }
                    onPositionChanged: mouse => {
                        if (!pressed || !root.shown || root.closing || root.motion < 0.85)
                            return
                        const dx = mouse.x - pressX
                        if (!panning && Math.abs(dx) > 10 && !root.rowFits(desk.ws, desk.height)) {
                            panning = true
                            root.focusWs = desk.ws
                            root.userHMoved = true
                            root.userMoved = true
                            root.stopHScroll()
                        }
                        if (panning) {
                            root.hScroll = root.clampHScroll(desk.ws, pressScroll - dx, desk.height)
                            root.hScrollTo = root.hScroll
                        }
                    }
                    onReleased: {
                        if (panning)
                            root.snapH()
                    }
                    onClicked: {
                        if (!panning)
                            root.focusWorkspace(desk.ws)
                    }
                    onWheel: wheel => root.handleWheel(wheel)
                }
            }
        }

        Image {
            id: screenVeil
            anchors.fill: parent
            visible: root.veil > 0.01 && root.screenSource !== ""
            opacity: root.veil
            source: root.screenSource
            fillMode: Image.Stretch
            cache: false
            asynchronous: false
            z: 20
            onStatusChanged: root.screenReady = status === Image.Ready
        }

        Item {
            id: keys
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: root.closeOverview()
            Keys.onReturnPressed: root.focusOutlined()
            Keys.onDownPressed: {
                root.userMoved = true
                root.keyboardLock = true
                root.lockX = -1
                root.lockY = -1
                root.snapTo(root.nearestIndex() + 1)
            }
            Keys.onUpPressed: {
                root.userMoved = true
                root.keyboardLock = true
                root.lockX = -1
                root.lockY = -1
                root.snapTo(root.nearestIndex() - 1)
            }
            Keys.onTabPressed: event => {
                // Super+Tab opens and closes this overview. Tab must not move
                // the outline, including the Tab that arrives with that bind.
                event.accepted = true
            }
            Keys.onLeftPressed: root.moveRow(-1)
            Keys.onRightPressed: root.moveRow(1)
        }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.TouchScreen
            onWheel: event => root.handleWheel(event)
        }

        MouseArea {
            anchors.fill: parent
            z: 40
            acceptedButtons: Qt.NoButton
            onWheel: wheel => root.handleWheel(wheel)
        }

        MouseArea {
            anchors.fill: parent
            z: -2
            onClicked: root.closeOverview()
            onWheel: wheel => root.handleWheel(wheel)
        }
    }

    NumberAnimation {
        id: sideRevealAnim
        target: root
        property: "sideReveal"
        from: 0
        to: 1
        duration: 120
        easing.type: Easing.OutCubic
    }
    NumberAnimation {
        id: motionAnim
        target: root
        property: "motion"
        duration: 250
        easing.type: Easing.InOutCubic
        onFinished: {
            if (root.closing && root.motion < 0.02)
                root.finishClose()
            else if (!root.closing && root.shown) {
                wallSrc.scheduleUpdate()
                sideRevealAnim.stop()
                sideRevealAnim.start()
                if (!root.livePreview)
                    previewDelay.restart()
                if (!root.userMoved)
                    root.syncScroll()
            }
        }
    }
    Timer {
        id: previewDelay
        interval: 90
        onTriggered: {
            if (root.shown && !root.closing)
                root.livePreview = true
        }
    }
    Timer {
        id: zoomHold
        interval: 16
        property int waited: 0
        onTriggered: {
            if (!root.shown || root.closing)
                return
            waited += interval
            const wallReady = !root.wallpaper || wallImage.status === Image.Ready
            if (!wallReady && waited < 48) {
                restart()
                return
            }
            wallSrc.scheduleUpdate()
            root.coverDesktop = true
            root.beginZoom()
        }
        onRunningChanged: if (running) waited = 0
    }
    Timer {
        id: zoomPaint
        interval: 16
        onTriggered: {
            if (root.shown && !root.closing)
                root.beginZoom()
        }
    }
    NumberAnimation {
        id: veilAnim
        target: root
        property: "veil"
        duration: 70
        easing.type: Easing.InOutCubic
        onFinished: root.beginZoom()
    }
    NumberAnimation { id: scrollAnim; target: root; property: "scroll"; duration: 180; easing.type: Easing.InOutCubic }
    NumberAnimation { id: hScrollAnim; target: root; property: "hScroll"; duration: 180; easing.type: Easing.InOutCubic }

    Timer {
        id: openHold
        interval: 16
        repeat: true
        property int waited: 0
        property int primedAt: -1
        onTriggered: {
            if (!root.shown || root.closing) {
                stop()
                return
            }
            waited += interval
            if ((!root.screenReady || !root.previewsReady()) && waited < 240)
                return
            if (!root.primed) {
                root.freezeGeometry()
                root.primed = true
                primedAt = waited
                return
            }
            if (waited < primedAt + 16)
                return
            stop()
            veilAnim.stop()
            veilAnim.from = root.veil
            veilAnim.to = 0
            veilAnim.duration = 70
            veilAnim.start()
        }
        onRunningChanged: if (running) primedAt = -1
    }

    Timer {
        id: groupRetry
        interval: 80
        repeat: true
        property int ticks: 0
        onTriggered: {
            root.refreshGroups()
            ticks += 1
            if (ticks >= 6)
                stop()
        }
        onRunningChanged: if (running) ticks = 0
    }

    Timer {
        id: closeWatch
        interval: 560
        onTriggered: if (root.shown && root.closing) root.finishClose()
    }

    Timer {
        id: hideWait
        interval: 16
        repeat: true
        property int ticks: 0
        property var after: null
        onTriggered: {
            ticks += 1
            const want = after && after.ws ? Number(after.ws) : 0
            const current = Hyprland.focusedWorkspace ? Number(Hyprland.focusedWorkspace.id) : 0
            if ((want && current === want && ticks >= 3) || ticks >= 14) {
                stop()
                hideTimer.after = after
                hideTimer.restart()
            }
        }
    }

    Timer {
        id: hideTimer
        interval: 48
        property var after: null
        onTriggered: root.hideOverlay()
    }

    Timer {
        id: restoreTimer
        interval: 80
        property var after: null
        onTriggered: root.restoreFocus(after)
    }

    Timer {
        id: restoreTimer2
        interval: 220
        property var after: null
        onTriggered: root.restoreFocus(after)
    }

    Timer {
        id: snapTimer
        interval: 180
        onTriggered: root.snapTo(root.nearestIndex())
    }

    Timer {
        id: hSnapTimer
        interval: 180
        onTriggered: root.snapH()
    }
}
