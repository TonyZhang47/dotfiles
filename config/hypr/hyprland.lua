------------------
---- MONITORS ----
------------------

-- settings window writes this. broken file falls back to the defaults.
local settings = {}
do
    local path = (os.getenv("HOME") or "") .. "/.config/hypr/settings.lua"
    local file = io.open(path, "r")
    if file then
        local text = file:read("*a")
        file:close()
        local chunk = load(text, path, "t")
        if chunk then
            local ok, result = pcall(chunk)
            if ok and type(result) == "table" then
                settings = result
            end
        end
    end
end

local home = os.getenv("HOME") or ""

local function opt(key, default)
    local value = settings[key]
    if value == nil then
        return default
    end
    return value
end

-- Preferred mode. on-power-source.sh can change the internal panel refresh.
hl.monitor({
    output   = "",
    mode     = opt("monitor_mode", "preferred"),
    position = "auto",
    scale    = tostring(opt("monitor_scale", 1)),
})

-- external outputs, unused
-- hl.monitor({
--     output   = "",
--     mode     = "preferred",
--     position = "auto",
--     scale    = "1.5",
-- })

-- Some XWayland apps ignore the scale otherwise
hl.config({
    xwayland = {
        force_zero_scaling = true,
    },
})


---------------------
---- MY PROGRAMS ----
---------------------

local terminal    = "kitty"
local fileManager = "xdg-open " .. home
local browser = "zen-browser"
local launcher = home .. "/.config/quickshell/scripts/toggle.sh launcher"
local runner = "rofi -show run"



-------------------
---- AUTOSTART ----
-------------------



hl.on("hyprland.start", function ()

-- only while this VT is the one on screen
hl.exec_cmd(home .. "/.config/hypr/scripts/import-session-env.sh")
--wallpaper
hl.exec_cmd(home .. "/.config/rice/build-cssreload.sh")
hl.exec_cmd("awww-daemon > /dev/null 2>&1 &")
hl.exec_cmd(home .. "/.config/quickshell/scripts/restore-wallpaper.sh")
-- quickshell
hl.exec_cmd("setsid -f " .. home .. "/.config/quickshell/scripts/ensure-qs.sh >/dev/null 2>&1")

hl.exec_cmd("playerctld daemon")
hl.exec_cmd("setsid -f " .. home .. "/.config/hypr/scripts/set-cursor.sh >/dev/null 2>&1")
hl.exec_cmd("systemctl --user start hyprpolkitagent")
hl.exec_cmd("systemctl --user start hyprsunset.service")
hl.exec_cmd("setsid -f " .. home .. "/.config/quickshell/scripts/restore-warm-light.sh >/dev/null 2>&1")

hl.exec_cmd(home .. "/.config/quickshell/scripts/on-power-source.sh")
hl.exec_cmd("pgrep -f '/quickshell/scripts/watch-wallpapers.sh' >/dev/null || setsid -f " .. home .. "/.config/quickshell/scripts/watch-wallpapers.sh >/dev/null 2>&1")
hl.exec_cmd("systemctl --user start clip-history.service")
hl.exec_cmd("systemctl --user start hardware-watch.service")
hl.exec_cmd("systemctl --user start wallpaper-watch.service")
hl.exec_cmd("systemctl --user start terminal-input-watch.service")
hl.exec_cmd("systemctl --user start faillock-watch.service")
hl.exec_cmd("systemctl --user start system-watch.service")
hl.exec_cmd("systemctl --user start battery-guard.service")
hl.exec_cmd("systemctl --user start memory-guard.service")
hl.exec_cmd(home .. "/.config/hypr/scripts/load-kinetic-scroll.sh")
end)


-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

hl.env("XCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("XCURSOR_SIZE", tostring(opt("cursor_size", 20)))
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("HYPRCURSOR_SIZE", tostring(opt("cursor_size", 20)))
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("PATH", home .. "/.local/bin:" .. (os.getenv("PATH") or "/usr/bin"))
-- AMD GPUs: keep GL and video decode on Mesa. The installer drops these on other hardware.
hl.env("LIBVA_DRIVER_NAME", "radeonsi")
hl.env("__GLX_VENDOR_LIBRARY_NAME", "mesa")
-- GTK apps stay open across wallpaper changes. cssreload rereads gtk.css.
hl.env("GTK_PATH", home .. "/.local/lib/gtk-3.0")
hl.env("GTK_MODULES", "cssreload")
-- less rings the terminal bell at end-of-file and on failed searches.
hl.env("LESS", "-Q")

-----------------------
---- LOOK AND FEEL ----
-----------------------

hl.config({
    general = {
        gaps_in  = opt("gaps_in", 9), -- visible gap is twice this
        gaps_out = opt("gaps_out", 18),
        float_gaps = opt("gaps_out", 18),

        border_size = opt("border_size", 0),

        resize_on_border = false,
        extend_border_grab_area = 0,
        hover_icon_on_border = false,
        allow_tearing = false,

        layout = "dwindle",
    },

    decoration = {
        rounding = opt("rounding", 14),

        active_opacity   = 1.0,
        inactive_opacity = 1.0, -- a fade shows the desk through the window

        blur = {
            enabled         = opt("blur", true),
            vibrancy        = 0.8,
            contrast        = 0.6,
            size            = opt("blur_size", 5),
            passes          = opt("blur_passes", 2),
            ignore_opacity  = true,
            new_optimizations = false, -- blinks the desk when a window moves
        },

        shadow = {
            enabled = opt("shadow", true),
            range = 4,
            render_power = 3,
        },
    },

    cursor = {
        no_hardware_cursors = true,
        min_refresh_rate = 120, -- software cursor crawls after a mode change
    },

    animations = {
        enabled = opt("animations", true),
    },
})

hl.curve("basic", { type = "bezier", points = { {0.05, 0.8}, {0.1, 1} } })
hl.curve("easeOut", { type = "bezier", points = { {0.16, 1.0}, {0.3, 1.0} } })
hl.curve("easeInOut", { type = "bezier", points = { {0.4, 0.0}, {0.2, 1.0} } })

hl.animation({ leaf = "global",      enabled = true, speed = 4, bezier = "easeOut" })
hl.animation({ leaf = "layersIn",    enabled = true, speed = 1.8, bezier = "easeOut",   style = "slide" })
hl.animation({ leaf = "layersOut",   enabled = true, speed = 1.6, bezier = "easeOut", style = "slide" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true, speed = 1.6, bezier = "easeOut" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.4, bezier = "easeOut" })
hl.animation({ leaf = "windows",     enabled = true, speed = 1.8, bezier = "easeOut" })
hl.animation({ leaf = "windowsOut",  enabled = true, speed = 1.6, bezier = "easeOut", style = "popin 96%" })
hl.animation({ leaf = "windowsIn",   enabled = true, speed = 1.7, bezier = "easeOut", style = "popin 96%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 1.6, bezier = "easeOut" })
hl.animation({ leaf = "fade",        enabled = true, speed = 1.4, bezier = "easeOut" })
hl.animation({ leaf = "workspaces",    enabled = false })
hl.animation({ leaf = "workspacesIn",  enabled = false })
hl.animation({ leaf = "workspacesOut", enabled = false })

hl.config({
    dwindle = {
        preserve_split = true,
        force_split = 2, -- second window always to the right (side by side)
    },
})

hl.config({
    master = {
        new_status = "master",
    },
})

hl.config({
    scrolling = {
        fullscreen_on_one_column = true,
    },
})

----------------
----  MISC  ----
----------------

hl.config({
    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
        disable_splash_rendering = true,
        key_press_enables_dpms = true,
        vrr = opt("vrr", 0), -- keep the panel in one refresh mode
        bell_sound = "none",
    },
})

-- Chromium/Electron windows tag colour management. Auto-HDR then modesets
-- the OLED on Super+B and the panel blanks until the switch finishes.
hl.config({
    render = {
        cm_auto_hdr = 0,
    },
})

-- centering on drag makes the corner clock jump
hl.config({
    binds = {
        drag_center_window = false,
    },
})


---------------
---- INPUT ----
---------------

hl.config({
    input = {
        kb_layout  = "us",
        kb_variant = opt("kb_variant", "dvorak"),
        kb_model   = "",
        kb_options = "",
        kb_rules   = "",
        repeat_rate = opt("repeat_rate", 25),
        repeat_delay = opt("repeat_delay", 300),
        follow_mouse = 2, -- hover focuses, click raises

        sensitivity = opt("sensitivity", 1.0), -- -1.0 to 1.0. 0 leaves the speed alone.
        accel_profile = opt("accel_profile", "flat"),
        force_no_accel = false,
        touchpad = {
            natural_scroll = opt("natural_scroll", false),
            scroll_factor = opt("scroll_factor", 0.7),
            tap_to_click = opt("tap_to_click", true),
        },
    },
})

hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace"
})

-- Touchpad fling after the fingers lift. Browsers keep their own kinetic
-- scrolling; kitty already has momentum in its scrollback.
-- Plugin keys use underscores, and they only exist after the plugin loads.
-- At startup load-kinetic-scroll.sh applies them; this covers later reloads.
-- pcall cannot hide unknown-key errors, so check that the plugin is loaded.
local kineticScrollLoaded = false
for _, plugin in ipairs(hl.get_loaded_plugins()) do
    if plugin.name == "hypr-kinetic-scroll" then
        kineticScrollLoaded = true
        break
    end
end
if kineticScrollLoaded then
    hl.config({
        plugin = {
            kinetic_scroll = {
                enabled = 1,
                decel = 0.92,
                min_velocity = 0.5,
                interval_ms = 8,
                delta_multiplier = 1.0,
                disable_in_browser = 1,
                stop_on_target_change = 1,
                disabled_classes = "kitty",
                debug = 0,
                stop_on_click = 0,
                stop_on_focus = 0,
            },
        },
    })
end

---------------------
---- KEYBINDINGS ----
---------------------


local mainMod = "SUPER"
local secondMod = "SUPER + SHIFT"

hl.bind(mainMod .. " + comma", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + apostrophe", hl.dsp.window.close())

-- alt+s copies text
hl.bind(mainMod .. " + S", hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/screenshot-bind.sh clip"))
hl.bind(secondMod .. " + S", hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/screenshot-bind.sh save"))
hl.bind("ALT + S", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/text-extractor.sh"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd(browser))
hl.bind(mainMod .. " + SPACE", hl.dsp.exec_cmd(launcher))
hl.bind(secondMod .. " + SPACE", hl.dsp.exec_cmd(runner))
-- from fullscreen, Super+H always exits fullscreen and unfloats
hl.bind(mainMod .. " + H", function()
    local w = nil
    if hl.get_active_window ~= nil then
        local ok, win = pcall(hl.get_active_window)
        if ok then w = win end
    end
    local fs = w and w.fullscreen
    local fsc = w and w.fullscreen_client
    local fullscreen = (type(fs) == "number" and fs ~= 0) or (type(fsc) == "number" and fsc ~= 0)
    if fullscreen then
        hl.config({ animations = { enabled = false } })
        pcall(function()
            hl.dispatch(hl.dsp.window.fullscreen_state({
                internal = 0,
                client = 0,
                action = "set",
            }))
        end)
        pcall(function()
            hl.dispatch(hl.dsp.window.float({ action = "off" }))
        end)
        hl.config({ animations = { enabled = true } })
        return
    end
    hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
end)
-- no anim, the shrink sits on the corner widgets
hl.bind(mainMod .. " + B", function()
    hl.config({ animations = { enabled = false } })
    pcall(function()
        hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen" }))
    end)
    hl.config({ animations = { enabled = true } })
end)

--hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))    -- dwindle only

hl.bind("SUPER + SHIFT + T", hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/toggle.sh wallpaper"))
hl.bind("SUPER + SHIFT + comma", hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/toggle.sh settings"))
hl.bind("SUPER + SHIFT + N", hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/toggle.sh notifications"))

-- close whatever is in front, otherwise pass the key
local function makoShowing()
    local pipe = io.popen("makoctl list -j 2>/dev/null")
    if not pipe then return false end
    local raw = pipe:read("*a") or ""
    pipe:close()
    return raw:find("{", 1, true) ~= nil
end

local function shellPanelOpen()
    local layers = hl.get_layers() or {}
    for _, layer in ipairs(layers) do
        local ns = layer.namespace
        if (ns == "quickshell" or ns == "qs-power" or ns == "qs-overview" or ns == "qs-wallpaper") and layer.mapped ~= false then
            return true
        end
    end
    return false
end

local function rofiOpen()
    for _, layer in ipairs(hl.get_layers() or {}) do
        if layer.namespace == "rofi" and layer.mapped ~= false then
            return true
        end
    end
    return false
end

-- slurp's layer is "selection"
local function regionSelectOpen()
    for _, layer in ipairs(hl.get_layers() or {}) do
        if layer.namespace == "selection" and layer.mapped ~= false then
            return true
        end
    end
    return false
end

hl.bind("Escape", function()
    if regionSelectOpen() then
        -- slurp never sees the key, kill it so it doesn't save a blank shot
        os.execute("pkill -f '[h]yprshot' >/dev/null 2>&1; pkill -x slurp >/dev/null 2>&1")
        return
    end
    if rofiOpen() then
        os.execute("pkill -x rofi >/dev/null 2>&1")
        return
    end
    if shellPanelOpen() then
        os.execute("timeout 1.5 " .. home .. "/.local/bin/qs ipc call shell hidePanels >/dev/null 2>&1")
        return
    end
    local notes = hl.notification.get() or {}
    for _, note in ipairs(notes) do
        local ok, alive = pcall(function() return note:is_alive() end)
        if ok and alive then
            pcall(function() note:dismiss() end)
            return
        end
    end
    if makoShowing() then
        os.execute("makoctl dismiss >/dev/null 2>&1")
        return
    end
    local win = hl.get_active_window()
    if not win then return end
    pcall(function()
        hl.dispatch(hl.dsp.pass({ window = win }))
    end)
end, { description = "Dismiss a notification or close a panel" })

hl.bind(secondMod .. " + A", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/specs.sh"))
hl.bind(mainMod .. " + C", hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/toggle-idle.sh"))
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/toggle-warm-light.sh"))

-- super+v is still focus-down
hl.bind("SUPER + ALT + V", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/clip-history.py pick"))

-- Hyprland keeps floats above a fullscreen window even after it is raised.
-- Lowering a float is what sends it back underneath.
local function floatsOverFullscreen(fs)
    local list = {}
    if fs == nil or fs.workspace == nil then return list end
    local mode = fs.fullscreen
    if type(mode) ~= "number" or mode == 0 then return list end
    for _, w in ipairs(hl.get_workspace_windows(fs.workspace) or {}) do
        if w.address ~= fs.address and w.floating and w.allowed_over_fullscreen
            and not w.pinned and not w.hidden and w.accepts_input
            and (w.class or "") ~= "" and (w.fullscreen or 0) == 0 then
            list[#list + 1] = w
        end
    end
    return list
end

local function coverFloats(fs)
    local floats = floatsOverFullscreen(fs)
    -- top down, so the lowered floats keep their order
    for i = #floats, 1, -1 do
        hl.dispatch(hl.dsp.window.alter_zorder({ mode = "bottom", window = floats[i] }))
    end
end

-- global so alt-tab.py and the overview can call it
function raiseFullscreen(selector)
    local w
    if selector ~= nil then
        w = hl.get_window(selector)
    else
        w = hl.get_active_window()
    end
    if w ~= nil then coverFloats(w) end
end

local function inside(pos, x, y, width, height)
    return pos.x >= x and pos.y >= y and pos.x < x + width and pos.y < y + height
end

local function insideWindow(pos, w)
    return inside(pos, w.at.x, w.at.y, w.size.x, w.size.y)
end

-- This runs before Hyprland moves focus, and hover may already have focused
-- the fullscreen window, so go by what is under the cursor.
local function clickRaisesFullscreen()
    local ws = hl.get_active_special_workspace() or hl.get_active_workspace()
    local fs = ws and ws.fullscreen_window
    if fs == nil then return end
    local floats = floatsOverFullscreen(fs)
    if #floats == 0 then return end

    local pos = hl.get_cursor_pos()
    if pos == nil or not insideWindow(pos, fs) then return end
    for _, w in ipairs(floats) do
        if insideWindow(pos, w) then return end
    end
    for _, w in ipairs(hl.get_windows({ mapped = true }) or {}) do
        if w.pinned and insideWindow(pos, w) then return end
    end
    -- panels, rofi and notifications sit above everything
    for _, layer in ipairs(hl.get_layers() or {}) do
        local above = layer.layer == 3 or (layer.layer == 2 and layer.above_fullscreen)
        if above and layer.namespace ~= "qs-stats" and layer.mapped ~= false and inside(pos, layer.x, layer.y, layer.w, layer.h) then
            return
        end
    end

    coverFloats(fs)
end

-- hover only focuses, a click raises. the click still reaches the app.
for _, button in ipairs({ "mouse:272", "mouse:273", "mouse:274" }) do
    hl.bind(button, function() pcall(clickRaisesFullscreen) end, { non_consuming = true })
end

-- focus and raise. arrows stay for the app.
local function focusRaise(direction)
    return function()
        local before = hl.get_active_window()
        hl.dispatch(hl.dsp.focus({ direction = direction }))
        hl.dispatch(hl.dsp.window.bring_to_top())
        local after = hl.get_active_window()
        if after ~= nil and (before == nil or before.address ~= after.address) then
            coverFloats(after)
        end
    end
end
hl.bind(mainMod .. " + M", focusRaise("left"))
hl.bind(mainMod .. " + Z", focusRaise("right"))
-- Super+Alt+Z toggles MangoHud in a game and the desktop stats overlay elsewhere.
function toggleMangoHud()
    local w = hl.get_active_window()
    local pid = w and tonumber(w.pid)
    if pid == nil or pid <= 0 then return false end
    local sockets = io.open("/proc/net/unix", "r")
    if sockets == nil then return false end
    local any = sockets:read("a"):find("@mangohud-", 1, true)
    sockets:close()
    if not any then return false end
    -- Hyprland reaps children itself, so read the answer from output.
    local pipe = io.popen(home .. "/.config/hypr/scripts/mangohud-toggle.py " .. math.floor(pid) .. " 2>/dev/null")
    if pipe == nil then return false end
    local answer = pipe:read("a") or ""
    pipe:close()
    return answer:find("toggled", 1, true) ~= nil
end
function toggleStats()
    local ok, toggled = pcall(toggleMangoHud)
    if not (ok and toggled) then
        hl.dispatch(hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/toggle.sh stats"))
    end
end
hl.bind("SUPER + ALT + Z", toggleStats)
hl.bind(mainMod .. " + V", focusRaise("up"))
hl.bind(mainMod .. " + W", focusRaise("down"))

hl.bind(secondMod .. " + M", hl.dsp.window.move({direction = "left"}))
hl.bind(secondMod .. " + Z", hl.dsp.window.move({direction = "right"}))
hl.bind(secondMod .. " + W", hl.dsp.window.move({direction = "down"}))
hl.bind(secondMod .. " + V", hl.dsp.window.move({direction = "up"}))

-- same as alt+arrows in the focused app
hl.bind(mainMod .. " + left",  hl.dsp.send_shortcut({ mods = "ALT", key = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.send_shortcut({ mods = "ALT", key = "right" }))
hl.bind(mainMod .. " + up",    hl.dsp.send_shortcut({ mods = "ALT", key = "up" }))
hl.bind(mainMod .. " + down",  hl.dsp.send_shortcut({ mods = "ALT", key = "down" }))

-- overlays don't take ctrl+shift+i
hl.bind(secondMod .. " + I", hl.dsp.exec_cmd("kitty -e " .. home .. "/.local/bin/qs log"))


-- keep 1-10 around so the pills don't disappear
for i = 1, 10 do
    hl.workspace_rule({
        workspace  = tostring(i),
        persistent = true,
    })
end

-- 0 is workspace 10
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key,             hl.dsp.focus({ workspace = i}))
    hl.bind(mainMod .. " + SHIFT + " .. key,     hl.dsp.window.move({ workspace = i }))
end

hl.bind(mainMod .. " + L", hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/toggle.sh power"))
hl.bind(mainMod .. " + F", hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/toggle.sh vpn"))
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/firefox-detach-tab.sh"))
hl.bind(mainMod .. " + I", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/tasks.sh"))

hl.layer_rule({
    name = "stats-still",
    match = { namespace = "^qs-stats$" },
    no_anim = true,
})

hl.layer_rule({
    name = "overview-still",
    match = { namespace = "^qs-overview$" },
    no_anim = true,
})

hl.layer_rule({
    name = "wallpaper-still",
    match = { namespace = "^qs-wallpaper$" },
    no_anim = true,
})

hl.layer_rule({
    name = "power-menu",
    match = { namespace = "^qs-power$" },
    blur = false,
    no_anim = true,
    order = 200,
})

local function workspaceId(ws)
    if type(ws) == "number" then return ws end
    if ws == nil then return nil end
    local ok, id = pcall(function() return ws.id end)
    if ok and type(id) == "number" then return id end
    return nil
end

-- a fullscreen window on another workspace does not count
local function anyFullscreen()
    local active = nil
    if hl.get_active_workspace ~= nil then
        local ok, ws = pcall(hl.get_active_workspace)
        if ok then active = workspaceId(ws) end
    end
    local ok, wins = pcall(hl.get_windows)
    if not ok or type(wins) ~= "table" then return false end
    for _, w in pairs(wins) do
        local readOk, fs = pcall(function() return w.fullscreen end)
        if readOk and fs == 2 then
            if active == nil then return true end
            local wsOk, ws = pcall(function() return w.workspace end)
            local id = wsOk and workspaceId(ws) or nil
            if id == nil or id == active then return true end
        end
    end
    return false
end
-- a float on top of fullscreen doesn't get hover focus otherwise
local function syncOverlayFocus()
    hl.config({
        input = {
            float_switch_override_focus = anyFullscreen() and 2 or 1,
        },
    })
end

local function syncOverlayFocusSoon()
    syncOverlayFocus()
    hl.timer(syncOverlayFocus, { timeout = 50, type = "oneshot" })
end

hl.on("window.fullscreen", function()
    syncOverlayFocusSoon()
end)

hl.on("window.close", function()
    syncOverlayFocusSoon()
end)

syncOverlayFocus()

local function activeWindow()
    if hl.get_active_window == nil then return nil end
    local ok, w = pcall(hl.get_active_window)
    if not ok then return nil end
    return w
end

-- alt+tab is the last two, super+tab zooms out every desktop
hl.bind("ALT + TAB", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/alt-tab.py"))
hl.bind("SUPER + TAB", hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/toggle.sh overview"))

hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- don't let the drag shrink a tiled window over the widgets
local dragCover = hl.window_rule({
    name = "drag-keep-cover",
    match = { class = ".*", float = false },
    min_size = { "window_w", "window_h" },
})
dragCover:set_enabled(false)

local function dragUncoversDesk()
    local w = activeWindow()
    if w == nil then return false end
    if type(w.fullscreen) == "number" and w.fullscreen ~= 0 then return false end
    return not w.floating
end

hl.bind(mainMod .. " + mouse:272", function()
    local uncover = dragUncoversDesk()
    if uncover then
        pcall(function() dragCover:set_enabled(true) end)
    end
    hl.dispatch(hl.dsp.window.drag())
    if uncover then
        pcall(function() dragCover:set_enabled(false) end)
    end
end, { mouse = true })
hl.bind(secondMod .. " + mouse:272", hl.dsp.window.resize(), { mouse = true })

hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/volume-key.sh up"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/volume-key.sh down"), { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/volume-key.sh mute"), { locked = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/mic-key.sh"), { locked = true })
hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/brightness-key.sh up"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown",hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/brightness-key.sh down"), { locked = true, repeating = true })

hl.bind("XF86AudioNext",  hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/media-key.sh next"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/media-key.sh toggle"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/media-key.sh toggle"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/media-key.sh prev"), { locked = true })


--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },

    suppress_event = "maximize",
})

-- new windows float at the size the app asks for. empty xwayland classes stay unmatched.
hl.window_rule({
    name  = "spawn-float",
    match = { class = ".+" },
    float = true,
    center = true,
})

hl.window_rule({
    name  = "spawn-float-initial",
    match = { initial_class = ".+" },
    float = true,
    center = true,
})

-- specs uses two columns at the normal kitty font
hl.window_rule({
    name  = "fastfetch-specs",
    match = { class = "^fastfetch-specs$" },
    float = true,
    center = true,
    size  = { "(monitor_w*0.98)", "(monitor_h*0.90)" },
})

hl.window_rule({
    name  = "htop-tasks",
    match = { class = "^htop-tasks$" },
    float = true,
    center = true,
    size  = { "(monitor_w*0.72)", "(monitor_h*0.82)" },
})

-- nudge if something is already on the spawn spot
local spawnCascadeOffset = 42
local spawnCascadeSlop = 24

local function spawnNear(pos, x, y)
    if pos == nil or pos.x == nil or pos.y == nil then return false end
    return math.abs(pos.x - x) <= spawnCascadeSlop and math.abs(pos.y - y) <= spawnCascadeSlop
end

local function spawnOtherFloats(w)
    local list
    if hl.get_workspace_windows ~= nil and w.workspace ~= nil then
        local ok, wins = pcall(hl.get_workspace_windows, w.workspace)
        if ok then list = wins end
    end
    if list == nil and hl.get_windows ~= nil then
        local ok, wins = pcall(hl.get_windows, { floating = true, mapped = true })
        if ok then list = wins end
    end
    return list or {}
end

local function vec2(value)
    if value == nil then return nil, nil end
    local okX, x = pcall(function() return value.x or value[1] end)
    local okY, y = pcall(function() return value.y or value[2] end)
    if not okX or not okY then return nil, nil end
    return tonumber(x), tonumber(y)
end

local function logicalMonitorSize(w)
    local mon = w and w.monitor or nil
    if mon == nil then return nil, nil end
    local scale = tonumber(mon.scale) or 1
    if scale <= 0 then scale = 1 end
    local width = tonumber(mon.width) or 0
    local height = tonumber(mon.height) or 0
    if width <= 0 or height <= 0 then return nil, nil end
    return math.floor(width / scale + 0.5), math.floor(height / scale + 0.5)
end

-- apps keep the size they ask for. missing size, or a size that does not fit
-- the screen, uses the 998x696 box. a later launch reuses that first size, so a
-- resize from the previous session is ignored.
local spawnFallbackW = 998
local spawnFallbackH = 696
local launchSizeFile = (os.getenv("HOME") or "") .. "/.local/state/hypr/launch-sizes"
local launchSizes = {}

local function loadLaunchSizes()
    launchSizes = {}
    local file = io.open(launchSizeFile, "r")
    if file == nil then return end
    for line in file:lines() do
        local class, width, height = line:match("^(%S+)%s+(%d+)%s+(%d+)$")
        if class ~= nil then
            launchSizes[class] = { tonumber(width), tonumber(height) }
        end
    end
    file:close()
end

local function saveLaunchSizes()
    os.execute("mkdir -p " .. string.format("%q", (os.getenv("HOME") or "") .. "/.local/state/hypr"))
    local file = io.open(launchSizeFile, "w")
    if file == nil then return end
    for class, size in pairs(launchSizes) do
        if size ~= nil and size[1] ~= nil and size[2] ~= nil then
            file:write(string.format("%s %d %d\n", class, size[1], size[2]))
        end
    end
    file:close()
end

loadLaunchSizes()

local function windowClassName(win)
    if win == nil then return "" end
    local ok, class = pcall(function() return win.class or win.initial_class end)
    if not ok then return "" end
    return string.lower(tostring(class or ""))
end

local function classAlreadyOpen(w)
    local class = windowClassName(w)
    local addr = tostring(w.address or "")
    if class == "" or hl.get_windows == nil then return false end
    local ok, wins = pcall(hl.get_windows)
    if not ok or type(wins) ~= "table" then return false end
    for _, other in pairs(wins) do
        if other ~= nil and windowClassName(other) == class then
            local otherAddr = tostring(other.address or "")
            if otherAddr ~= "" and otherAddr ~= addr then
                local mappedOk, mapped = pcall(function() return other.mapped end)
                if not mappedOk or mapped ~= false then
                    return true
                end
            end
        end
    end
    return false
end

local function fallbackSize(monW, monH)
    local targetW, targetH = spawnFallbackW, spawnFallbackH
    if monW ~= nil and monH ~= nil then
        targetW = math.min(targetW, monW)
        targetH = math.min(targetH, monH)
    end
    return targetW, targetH
end

local function sizeFits(winW, winH, monW, monH)
    if winW == nil or winH == nil or winW <= 1 or winH <= 1 then return false end
    if monW == nil or monH == nil then return true end
    return winW < monW and winH < monH
end

local function zenRestoreHasNoSize()
    local home = os.getenv("HOME") or ""
    local profiles = io.open(home .. "/.config/zen/profiles.ini", "r")
    if profiles == nil then return true end
    local path = nil
    local section = ""
    for line in profiles:lines() do
        local nextSection = line:match("^%[(.+)%]$")
        if nextSection ~= nil then section = nextSection end
        local value = line:match("^Path=(.+)$")
        if value ~= nil and path == nil and section:match("^Profile") then
            path = value
        end
        local installed = line:match("^Default=(.+)$")
        if installed ~= nil and section:match("^Install") then
            path = installed
        end
    end
    profiles:close()
    if path == nil or path == "" then return true end
    local file = io.open(home .. "/.config/zen/" .. path .. "/xulstore.json", "r")
    if file == nil then return true end
    local text = file:read("*a") or ""
    file:close()
    local width = text:match('"main%-window"%s*:%s*{[^}]*"width"%s*:%s*"(%d+)"')
    local height = text:match('"main%-window"%s*:%s*{[^}]*"height"%s*:%s*"(%d+)"')
    local sizemode = text:match('"main%-window"%s*:%s*{[^}]*"sizemode"%s*:%s*"([^"]+)"')
    if width == nil or height == nil then return true end
    if sizemode == "maximized" and tonumber(width) <= 296 and tonumber(height) <= 296 then
        return true
    end
    return false
end

local function requestedSize(w, monW, monH)
    local winW, winH = vec2(w.size)
    local asked = winW ~= nil and winH ~= nil and winW > 1 and winH > 1
    -- Hyprland gives 640x400 when the client does not ask for a size.
    if asked and winW == 640 and winH == 400 then asked = false end
    -- Firefox and Zen save sizemode=maximized at 296x296. Hyprland ignores
    -- maximize, so that restore is not a usable asked size.
    local class = windowClassName(w)
    local title = tostring(w.title or w.initial_title or "")
    if asked and class == "firefox-developer-edition" and title:find("Mozilla Firefox", 1, true) and winH < 400 then
        asked = false
    end
    if asked and class == "zen" and title:find("Zen Browser", 1, true) and zenRestoreHasNoSize() then
        asked = false
    end
    -- Hyprland clamps an oversized request to the monitor before window.open,
    -- so a window that already fills the screen did not fit at the size asked for.
    if asked and sizeFits(winW, winH, monW, monH) then
        return winW, winH
    end
    return nil, nil
end

local function applyWindowSize(w, targetW, targetH)
    local winW, winH = vec2(w.size)
    if winW == targetW and winH == targetH then return end
    hl.dispatch(hl.dsp.window.resize({
        window = w,
        x = targetW,
        y = targetH,
    }))
    hl.dispatch(hl.dsp.window.center({ window = w }))
end

-- sizes that keep the app usable. a saved splash or a clipped request loses to these.
local preferredLaunchSize = {
    spotify = { 1181, 885 },
    discord = { 1280, 720 },
    steam = { 1280, 800 },
    ["org.pulseaudio.pavucontrol"] = { 1100, 560 },
    ["net.lutris.lutris"] = { 998, 696 },
    ["com.github.wwmm.easyeffects"] = { 1200, 720 },
}

local function isSplashWindow(w)
    local title = string.lower(tostring(w.title or w.initial_title or ""))
    local winW, winH = vec2(w.size)
    if title:find("updater", 1, true) then return true end
    if winW ~= nil and winH ~= nil and winH <= 160 and winW <= 500 then return true end
    return false
end

local function savedSizeUsable(saved)
    if saved == nil or saved[1] == nil or saved[2] == nil then return false end
    if saved[2] <= 160 and saved[1] <= 500 then return false end
    return true
end

local function fitOpenedWindow(w)
    local class = windowClassName(w)
    if isSplashWindow(w) then return end

    local monW, monH = logicalMonitorSize(w)
    local askedW, askedH = requestedSize(w, monW, monH)
    local mainWindow = class ~= "" and not classAlreadyOpen(w)
    local saved = mainWindow and launchSizes[class] or nil
    if not savedSizeUsable(saved) then saved = nil end

    local preferred = preferredLaunchSize[class]
    if preferred ~= nil and sizeFits(preferred[1], preferred[2], monW, monH) then
        askedW, askedH = preferred[1], preferred[2]
        saved = nil
    end

    local targetW, targetH
    if saved ~= nil and sizeFits(saved[1], saved[2], monW, monH) then
        targetW, targetH = saved[1], saved[2]
    elseif askedW ~= nil and askedH ~= nil then
        targetW, targetH = askedW, askedH
    else
        targetW, targetH = fallbackSize(monW, monH)
    end

    applyWindowSize(w, targetW, targetH)

    if mainWindow then
        launchSizes[class] = { targetW, targetH }
        saveLaunchSizes()
    end
end

local function refitWindowSoon(w)
    if w == nil or hl.timer == nil then return end
    local addr = tostring(w.address or "")
    if addr == "" then return end
    hl.timer(function()
        if hl.get_windows == nil then return end
        local ok, wins = pcall(hl.get_windows)
        if not ok or type(wins) ~= "table" then return end
        for _, win in pairs(wins) do
            if win ~= nil and tostring(win.address or "") == addr then
                if isSplashWindow(win) then return end
                local class = windowClassName(win)
                local preferred = preferredLaunchSize[class]
                local winW, winH = vec2(win.size)
                if preferred ~= nil and winW ~= nil and winH ~= nil and (winW < preferred[1] or winH < preferred[2]) then
                    fitOpenedWindow(win)
                end
                return
            end
        end
    end, { timeout = 2500, type = "oneshot" })
end

hl.on("window.open", function(w)
    if w == nil then return end
    local class = string.lower(tostring(w.class or w.initial_class or ""))
    if class == "" or class == "rofi" or class == "hyprland-run" then return end

    if not w.floating then
        hl.dispatch(hl.dsp.window.float({ action = "set", window = w }))
        hl.dispatch(hl.dsp.window.center({ window = w }))
    end

    fitOpenedWindow(w)
    refitWindowSoon(w)

    local at = w.at
    if at == nil or at.x == nil or at.y == nil then return end

    local addr = tostring(w.address or "")
    local wsId = w.workspace and w.workspace.id or nil
    local coversCenter = false
    local alreadyOffset = false
    for _, other in ipairs(spawnOtherFloats(w)) do
        if other ~= nil and other.floating and tostring(other.address or "") ~= addr then
            local otherWs = other.workspace and other.workspace.id or nil
            if wsId == nil or otherWs == nil or otherWs == wsId then
                if spawnNear(other.at, at.x, at.y) then
                    coversCenter = true
                elseif spawnNear(other.at, at.x + spawnCascadeOffset, at.y + spawnCascadeOffset) then
                    alreadyOffset = true
                end
            end
        end
    end

    if coversCenter and not alreadyOffset then
        hl.dispatch(hl.dsp.window.move({
            window = w,
            x = spawnCascadeOffset,
            y = spawnCascadeOffset,
            relative = true,
        }))
    end
end)

hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },

    no_focus = true,
})


hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },

    move  = "20 monitor_h-120",
    float = true,
})

-- Super+D arms this with the source window offset, then turns it back off.
hl.window_rule({
    name    = "firefox-detach-spawn",
    enabled = false,
    match   = { class = "^firefox-developer-edition$" },
    float   = true,
    move    = { 0, 0 },
})
