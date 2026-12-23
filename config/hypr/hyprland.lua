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

local function opt(key, default)
    local value = settings[key]
    if value == nil then
        return default
    end
    return value
end

-- eDP-1 only. on-power-source.sh flips 120/60.
hl.monitor({
    output   = "eDP-1",
    mode     = opt("monitor_mode", "2880x1800"),
    position = "auto",
    scale    = tostring(opt("monitor_scale", 1.5)),
})

-- external outputs, unused
-- hl.monitor({
--     output   = "",
--     mode     = "preferred",
--     position = "auto",
--     scale    = "1.5",
-- })

-- spotify/discord ignore the scale otherwise
hl.config({
    xwayland = {
        force_zero_scaling = true,
    },
})


---------------------
---- MY PROGRAMS ----
---------------------

local terminal    = "kitty"
local fileManager = "nemo"
local browser = "firefox-developer-edition"
local music = "spotify"
local notion = "firefox-developer-edition https://calendar.notion.so/"
local launcher = "__HOME__/.config/quickshell/scripts/toggle.sh launcher"
local runner = "rofi -show run"



-------------------
---- AUTOSTART ----
-------------------



hl.on("hyprland.start", function ()

-- only while this VT is the one on screen
hl.exec_cmd("__HOME__/.config/hypr/scripts/import-session-env.sh")
--wallpaper
hl.exec_cmd("__HOME__/.config/rice/build-cssreload.sh")
hl.exec_cmd("awww-daemon > /dev/null 2>&1 &")
hl.exec_cmd("__HOME__/.config/quickshell/scripts/restore-wallpaper.sh")
-- quickshell
hl.exec_cmd("setsid -f __HOME__/.config/quickshell/scripts/ensure-qs.sh >/dev/null 2>&1")

hl.exec_cmd("playerctld daemon")
hl.exec_cmd("setsid -f __HOME__/.config/hypr/scripts/set-cursor.sh >/dev/null 2>&1")
hl.exec_cmd("systemctl --user start hyprpolkitagent")
hl.exec_cmd("systemctl --user start hyprsunset.service")
hl.exec_cmd("setsid -f __HOME__/.config/quickshell/scripts/restore-warm-light.sh >/dev/null 2>&1")

hl.exec_cmd("__HOME__/.config/quickshell/scripts/on-power-source.sh")
hl.exec_cmd("pgrep -f '/quickshell/scripts/watch-wallpapers.sh' >/dev/null || setsid -f __HOME__/.config/quickshell/scripts/watch-wallpapers.sh >/dev/null 2>&1")
hl.exec_cmd("systemctl --user start clip-history.service")
hl.exec_cmd("systemctl --user start hardware-watch.service")
hl.exec_cmd("systemctl --user start wallpaper-watch.service")
end)


-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

hl.env("XCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("XCURSOR_SIZE", tostring(opt("cursor_size", 20)))
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("HYPRCURSOR_SIZE", tostring(opt("cursor_size", 20)))
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("PATH", "__HOME__/.local/bin:" .. (os.getenv("PATH") or "/usr/bin"))
-- Laptop panel is on the AMD GPU. Keep GL and video decode there.
hl.env("LIBVA_DRIVER_NAME", "radeonsi")
hl.env("__GLX_VENDOR_LIBRARY_NAME", "mesa")
-- Nemo stays open across wallpaper changes. cssreload rereads gtk.css.
hl.env("GTK_PATH", "__HOME__/.local/lib/gtk-3.0")
hl.env("GTK_MODULES", "cssreload")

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
            scroll_factor = opt("scroll_factor", 0.2),
            tap_to_click = opt("tap_to_click", true),
        },
    },
})

hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace"
})

---------------------
---- KEYBINDINGS ----
---------------------


local mainMod = "SUPER"
local secondMod = "SUPER + SHIFT"

hl.bind(mainMod .. " + comma", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + apostrophe", hl.dsp.window.close())

-- alt+s copies text
hl.bind(mainMod .. " + S", hl.dsp.exec_cmd("__HOME__/.config/quickshell/scripts/screenshot-bind.sh clip"))
hl.bind(secondMod .. " + S", hl.dsp.exec_cmd("__HOME__/.config/quickshell/scripts/screenshot-bind.sh save"))
hl.bind("ALT + S", hl.dsp.exec_cmd("__HOME__/.config/hypr/scripts/text-extractor.sh"))
hl.bind(mainMod .. " + semicolon", hl.dsp.exec_cmd(notion))

--hl.bind(mainMod .. " + G", hl.dsp.exec_cmd("supergfxctl -m Integrated"))
--hl.bind(mainMod .. " + C", hl.dsp.exec_cmd("supergfxctl -m Hybrid"))

hl.bind(mainMod .. " + A", hl.dsp.exec_cmd("rog-control-center"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd(browser))
hl.bind(mainMod .. " + J", hl.dsp.exec_cmd(music))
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

hl.bind("SUPER + SHIFT + T", hl.dsp.exec_cmd("__HOME__/.config/quickshell/scripts/toggle.sh wallpaper"))
hl.bind("SUPER + SHIFT + comma", hl.dsp.exec_cmd("__HOME__/.config/quickshell/scripts/toggle.sh settings"))
hl.bind("SUPER + SHIFT + N", hl.dsp.exec_cmd("__HOME__/.config/quickshell/scripts/toggle.sh notifications"))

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
        os.execute("timeout 1.5 __HOME__/.local/bin/qs ipc call shell hidePanels >/dev/null 2>&1")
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

hl.bind(secondMod .. " + A", hl.dsp.exec_cmd("__HOME__/.config/hypr/scripts/specs.sh"))
hl.bind(mainMod .. " + C", hl.dsp.exec_cmd("__HOME__/.config/quickshell/scripts/toggle-idle.sh"))
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd("__HOME__/.config/quickshell/scripts/toggle-warm-light.sh"))

-- super+v is still focus-down
hl.bind("SUPER + ALT + V", hl.dsp.exec_cmd("__HOME__/.config/hypr/scripts/clip-history.py pick"))

-- focus and raise. arrows stay for the app.
local function focusRaise(direction)
    return function()
        hl.dispatch(hl.dsp.focus({ direction = direction }))
        hl.dispatch(hl.dsp.window.bring_to_top())
    end
end
hl.bind(mainMod .. " + M", focusRaise("left"))
hl.bind(mainMod .. " + Z", focusRaise("right"))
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
hl.bind(secondMod .. " + I", hl.dsp.exec_cmd("kitty -e __HOME__/.local/bin/qs log"))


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

hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("__HOME__/.config/quickshell/scripts/toggle.sh power"))
hl.bind(mainMod .. " + F", hl.dsp.exec_cmd("__HOME__/.config/quickshell/scripts/toggle.sh vpn"))
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd("__HOME__/.config/hypr/scripts/firefox-detach-tab.sh"))
hl.bind(mainMod .. " + I", hl.dsp.exec_cmd("__HOME__/.config/hypr/scripts/tasks.sh"))

-- home set is saved but left unmapped. F4 toggles the centered overlay above windows.
hl.layer_rule({
    name = "desk-still",
    match = { namespace = "^qs-desk$" },
    no_anim = true,
    animation = "fade",
})

hl.layer_rule({
    name = "desk-overlay",
    match = { namespace = "^qs-overlay$" },
    no_anim = true,
    animation = "fade",
    order = 100,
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

-- off at login. the flag survives a reload, not a reboot.
local deskStatePath = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/desk-overlay"

local function deskRequest(arg)
    local mapped = arg
    if arg == "overlay-on" then mapped = "overlayOn"
    elseif arg == "overlay-off" then mapped = "overlayOff"
    elseif arg == "home-show" then mapped = "homeShow"
    elseif arg == "desk-hold" then mapped = "deskHold"
    elseif arg == "desk-show" then mapped = "deskShow"
    end
    return "__HOME__/.local/bin/qs ipc call shell " .. mapped .. " >/dev/null 2>&1"
end

local function readDeskRaised()
    local f = io.open(deskStatePath, "r")
    if not f then return false end
    local line = f:read("*l")
    f:close()
    return line ~= "0"
end

local function writeDeskRaised(raised)
    local f = io.open(deskStatePath, "w")
    if not f then return end
    f:write(raised and "1\n" or "0\n")
    f:close()
end

local function workspaceId(ws)
    if type(ws) == "number" then return ws end
    if ws == nil then return nil end
    local ok, id = pcall(function() return ws.id end)
    if ok and type(id) == "number" then return id end
    return nil
end

-- mapping the desk under a real fullscreen sticks the layer at alpha 0.
-- a fullscreen window on another workspace does not.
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

local function pushOverlay()
    local arg = readDeskRaised() and "overlay-on" or "overlay-off"
    hl.dispatch(hl.dsp.exec_cmd(deskRequest(arg)))
end

local function showHome()
    if anyFullscreen() then return end
    hl.dispatch(hl.dsp.exec_cmd(deskRequest("home-show")))
end

hl.bind("F4", function()
    writeDeskRaised(not readDeskRaised())
    pushOverlay()
end)

hl.on("window.fullscreen", function()
    showHome()
    pushOverlay()
    syncOverlayFocusSoon()
end)

hl.on("window.close", function()
    syncOverlayFocusSoon()
end)

syncOverlayFocus()

-- quickshell isn't ready on the first timer
local qsReadyPath = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/qs-ready"
local function bootDesk(left)
    return function()
        local ready = io.open(qsReadyPath, "r")
        if ready then ready:close() end
        if (not ready or anyFullscreen()) and left > 0 then
            hl.timer(bootDesk(left - 1), { timeout = 500, type = "oneshot" })
            return
        end
        showHome()
        pushOverlay()
    end
end
hl.timer(bootDesk(360), { timeout = 500, type = "oneshot" })

local function activeWindow()
    if hl.get_active_window == nil then return nil end
    local ok, w = pcall(hl.get_active_window)
    if not ok then return nil end
    return w
end

-- alt+tab is the last two, super+tab zooms out every desktop
hl.bind("ALT + TAB", hl.dsp.exec_cmd("__HOME__/.config/hypr/scripts/alt-tab.py"))
hl.bind("SUPER + TAB", hl.dsp.exec_cmd("__HOME__/.config/quickshell/scripts/toggle.sh overview"))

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

hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("__HOME__/.config/quickshell/scripts/volume-key.sh up"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("__HOME__/.config/quickshell/scripts/volume-key.sh down"), { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("__HOME__/.config/quickshell/scripts/volume-key.sh mute"), { locked = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("__HOME__/.config/quickshell/scripts/mic-key.sh"), { locked = true })
hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd("__HOME__/.config/quickshell/scripts/brightness-key.sh up"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown",hl.dsp.exec_cmd("__HOME__/.config/quickshell/scripts/brightness-key.sh down"), { locked = true, repeating = true })

hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("__HOME__/.config/quickshell/scripts/media-key.sh next"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("__HOME__/.config/quickshell/scripts/media-key.sh toggle"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("__HOME__/.config/quickshell/scripts/media-key.sh toggle"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("__HOME__/.config/quickshell/scripts/media-key.sh prev"), { locked = true })


--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },

    suppress_event = "maximize",
})

-- new windows float. empty xwayland classes stay unmatched.
hl.window_rule({
    name  = "spawn-float",
    match = { class = ".+" },
    float = true,
    center = true,
    size  = { "(monitor_w*0.52)", "(monitor_h*0.58)" },
})

hl.window_rule({
    name  = "spawn-float-initial",
    match = { initial_class = ".+" },
    float = true,
    center = true,
    size  = { "(monitor_w*0.52)", "(monitor_h*0.58)" },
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
    name  = "btop-tasks",
    match = { class = "^btop-tasks$" },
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

hl.on("window.open", function(w)
    if w == nil then return end
    local class = string.lower(tostring(w.class or w.initial_class or ""))
    if class == "" or class == "rofi" or class == "hyprland-run" then return end

    if not w.floating then
        hl.dispatch(hl.dsp.window.float({ action = "set", window = w }))
        hl.dispatch(hl.dsp.window.center({ window = w }))
    end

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
