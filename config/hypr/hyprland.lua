-- This is an example Hyprland Lua config file.
-- Refer to the wiki for more information.
-- https://wiki.hypr.land/configuring/

-- Please note not all available settings / options are set here.
-- For a full list, see the wiki

-- You can (and should!!) split this configuration into multiple files
-- Create your files separately and then require them like this:
-- require("myColors")


------------------
---- MONITORS ----
------------------

-- Startup mode. on-power-source.sh moves this panel to 60 Hz on battery
-- and back to 120 Hz while charging. Named so it does not override
-- DisplayLink and other external screens.
hl.monitor({
    output   = "eDP-1",
    mode     = "2880x1800@120",
    position = "auto",
    scale    = "1.5",
})

-- USB DisplayLink screens and any other external output.
-- hl.monitor({
--     output   = "",
--     mode     = "preferred",
--     position = "auto",
--     scale    = "1.5",
-- })

-- XWayland apps (Spotify, Discord) ignore the monitor scale and come up
-- the wrong size. Render them at 1x and let Hyprland scale the window.
hl.config({
    xwayland = {
        force_zero_scaling = true,
    },
})


---------------------
---- MY PROGRAMS ----
---------------------

-- Set programs that you use
local terminal    = "kitty"
local fileManager = "nemo"
local browser = "firefox-developer-edition"
local music = "spotify"
local notion = "firefox-developer-edition https://calendar.notion.so/"
local launcher = "rofi -show drun -show-icons"
local runner = "rofi -show run"



-------------------
---- AUTOSTART ----
-------------------



-- See https://wiki.hypr.land/configuring/core/autostart/

-- Autostart necessary processes (like notifications daemons, status bars, etc.)
-- Or execute your favorite apps at launch like this:
--
hl.on("hyprland.start", function () 
 -- hl.exec_cmd(terminal)
 -- hl.exec_cmd("nm-applet")

--wallpaper
hl.exec_cmd("awww-daemon > /dev/null 2>&1 &")
hl.exec_cmd("/home/ping/.config/ags/scripts/restore-wallpaper.sh")
-- AGS draws the control-center and wallpaper picker overlays.
hl.exec_cmd("setsid -f /home/ping/.config/ags/scripts/ensure-ags.sh >/dev/null 2>&1")

hl.exec_cmd("playerctld daemon")
hl.exec_cmd("setsid -f /home/ping/.config/hypr/scripts/set-cursor.sh >/dev/null 2>&1")
hl.exec_cmd("systemctl --user start hyprpolkitagent")
hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE DISPLAY XDG_RUNTIME_DIR")
hl.exec_cmd("systemctl --user start hyprsunset.service")
hl.exec_cmd("setsid -f /home/ping/.config/ags/scripts/restore-warm-light.sh >/dev/null 2>&1")

hl.exec_cmd("/home/ping/.config/ags/scripts/on-power-source.sh")
hl.exec_cmd("pgrep -f '/ags/scripts/watch-wallpapers.sh' >/dev/null || setsid -f /home/ping/.config/ags/scripts/watch-wallpapers.sh >/dev/null 2>&1")
hl.exec_cmd("systemctl --user start clip-history.service")
end)


-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

-- See https://wiki.hypr.land/configuring/core/environment-variables/

hl.env("XCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("XCURSOR_SIZE", "20")
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("HYPRCURSOR_SIZE", "20")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("PATH", "/home/ping/.local/bin:" .. (os.getenv("PATH") or "/usr/bin"))

-----------------------
----- PERMISSIONS -----
-----------------------

-- See https://wiki.hypr.land/configuring/core/advanced-configuration/permissions/
-- Please note permission changes here require a Hyprland restart and are not applied on-the-fly
-- for security reasons

-- hl.config({
--   ecosystem = {
--     enforce_permissions = true,
--   },
-- })

-- hl.permission("/usr/(bin|local/bin)/grim", "screencopy", "allow")
-- hl.permission("/usr/(lib|libexec|lib64)/xdg-desktop-portal-hyprland", "screencopy", "allow")
-- hl.permission("/usr/(bin|local/bin)/hyprpm", "plugin", "allow")


-----------------------
---- LOOK AND FEEL ----
-----------------------

-- Refer to https://wiki.hypr.land/configuring/core/config-options/
-- Zenities look. Keybinds below are unchanged.
hl.config({
    general = {
        -- Hyprland adds gaps_in on both sides of a split, so the visible
        -- gutter is twice this value (18px).
        gaps_in  = 9,
        gaps_out = 18,
        -- Floating windows use the same outer gap. Real fullscreen ignores it.
        float_gaps = 18,

        border_size = 0,

        resize_on_border = false,
        extend_border_grab_area = 0,
        hover_icon_on_border = false,
        allow_tearing = false,

        layout = "dwindle",
    },

    decoration = {
        rounding = 14,

        active_opacity   = 1.0,
        -- Stay fully opaque. A fade to 0.9 shows the desktop overlay
        -- through the window and blinks it when a drag starts.
        inactive_opacity = 1.0,

        blur = {
            enabled         = true,
            vibrancy        = 0.8,
            contrast        = 0.6,
            size            = 5,
            passes          = 2,
            ignore_opacity  = true,
            -- The cached blur buffer is cleared for a frame when a
            -- window moves, which blinks the overlay underneath.
            new_optimizations = false,
        },

        shadow = {
            enabled = true,
            range = 4,
            render_power = 3,
        },
    },

    cursor = {
        no_hardware_cursors = true,
        -- Software cursor otherwise updates at 24 Hz while the panel
        -- settles after boot or a refresh-rate change.
        min_refresh_rate = 120,
    },

    animations = {
        enabled = true,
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
hl.animation({ leaf = "workspaces",  enabled = true, speed = 2.0, bezier = "easeOut", style = "slide" })

-- Ref https://wiki.hypr.land/configuring/core/rules/workspace-rules/
-- "Smart gaps" / "No gaps when only"
-- uncomment all if you wish to use that.
-- hl.workspace_rule({ workspace = "w[tv1]", gaps_out = 0, gaps_in = 0 })
-- hl.workspace_rule({ workspace = "f[1]",   gaps_out = 0, gaps_in = 0 })
-- hl.window_rule({
--     name  = "no-gaps-wtv1",
--     match = { float = false, workspace = "w[tv1]" },
--     border_size = 0,
--     rounding    = 0,
-- })
-- hl.window_rule({
--     name  = "no-gaps-f1",
--     match = { float = false, workspace = "f[1]" },
--     border_size = 0,
--     rounding    = 0,
-- })

-- See https://wiki.hypr.land/configuring/layouts/dwindle-layout/ for more
hl.config({
    dwindle = {
        preserve_split = true,
        force_split = 2, -- second window always to the right (side by side)
    },
})

-- See https://wiki.hypr.land/configuring/layouts/master-layout/ for more
hl.config({
    master = {
        new_status = "master",
    },
})

-- See https://wiki.hypr.land/configuring/layouts/scrolling-layout/ for more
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
        -- Fullscreen only. Always-on VRR lets the desktop drop its
        -- refresh for a few seconds after a mode change, which makes
        -- the pointer and scrolling feel slow.
        vrr = 2,
    },
})

-- Keep the point under the cursor when a tiled window is picked up.
-- Centering it on the cursor makes the corner clock look like it jumps.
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
        kb_variant = "dvorak",
        kb_model   = "",
        kb_options = "",
        kb_rules   = "",
repeat_rate = 25,
repeat_delay = 300,
        -- 2 keeps hover and click apart. The window under the cursor gets
        -- pointer focus, and a click is what gives it keyboard focus.
        follow_mouse = 2,

        sensitivity = 1.0, -- -1.0 to 1.0. 0 leaves the speed alone.
        accel_profile = "flat",
        force_no_accel = false,
        touchpad = {
            natural_scroll = false,
            scroll_factor = 0.2,
        },
    },
})

hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace"
})

-- Example per-device config
-- See https://wiki.hypr.land/configuring/core/devices/ for more
hl.device({
    name        = "epic-mouse-v1",
    sensitivity = -0.5,
})


---------------------
---- KEYBINDINGS ----
---------------------


local mainMod = "SUPER" -- Sets "Windows" key as main modifier
local secondMod = "SUPER + SHIFT"

-- Example binds, see https://wiki.hypr.land/configuring/core/binds/ for more
hl.bind(mainMod .. " + comma", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + apostrophe", hl.dsp.window.close())

--Screenshot. Alt+S copies text from a region.
hl.bind(mainMod .. " + S", hl.dsp.exec_cmd("/home/ping/.config/ags/scripts/screenshot-bind.sh clip"))
hl.bind(secondMod .. " + S", hl.dsp.exec_cmd("/home/ping/.config/ags/scripts/screenshot-bind.sh save"))
hl.bind("ALT + S", hl.dsp.exec_cmd("/home/ping/.config/hypr/scripts/text-extractor.sh"))
hl.bind(mainMod .. " + semicolon", hl.dsp.exec_cmd(notion))

--hl.bind(mainMod .. " + G", hl.dsp.exec_cmd("supergfxctl -m Integrated"))
--hl.bind(mainMod .. " + C", hl.dsp.exec_cmd("supergfxctl -m Hybrid"))

hl.bind(secondMod .. " + apostrophe", hl.dsp.exec_cmd("/home/ping/.local/bin/hyprshutdown --post-cmd 'systemctl poweroff'"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd(browser))
hl.bind(mainMod .. " + J", hl.dsp.exec_cmd(music))
hl.bind(mainMod .. " + SPACE", hl.dsp.exec_cmd(launcher))
hl.bind(secondMod .. " + SPACE", hl.dsp.exec_cmd(runner))
hl.bind(mainMod .. " + H", hl.dsp.window.float({ action = "toggle" }))
-- Snap fullscreen. An animated shrink keeps the window over the
-- corner widgets for a moment after you leave.
hl.bind(mainMod .. " + B", function()
    hl.config({ animations = { enabled = false } })
    pcall(function()
        hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen" }))
    end)
    hl.config({ animations = { enabled = true } })
end)

hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
--hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))    -- dwindle only

-- Wallpaper picker: live GIFs plus static stills.
hl.bind("SUPER + SHIFT + T", hl.dsp.exec_cmd("/home/ping/.config/ags/scripts/toggle.sh wallpaper"))

-- Idle lock: dim, lock, and sleep after idle. The sleep-only helper stays either way.
hl.bind(mainMod .. " + C", hl.dsp.exec_cmd("/home/ping/.config/ags/scripts/toggle-idle.sh"))

-- Warm light (hyprsunset).
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd("/home/ping/.config/ags/scripts/toggle-warm-light.sh"))

-- Clipboard history. Super+V is still focus-down.
hl.bind("SUPER + ALT + V", hl.dsp.exec_cmd("/home/ping/.config/hypr/scripts/clip-history.py pick"))

-- Super + M/Z/W/V focuses that way and raises the window to the front.
-- Super+arrows stay for in-app history.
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

-- Super+arrows: same as Alt+arrows in the focused app
-- (browser/file-manager back, forward, up a folder, open).
hl.bind(mainMod .. " + left",  hl.dsp.send_shortcut({ mods = "ALT", key = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.send_shortcut({ mods = "ALT", key = "right" }))
hl.bind(mainMod .. " + up",    hl.dsp.send_shortcut({ mods = "ALT", key = "up" }))
hl.bind(mainMod .. " + down",  hl.dsp.send_shortcut({ mods = "ALT", key = "down" }))

-- GTK Inspector for AGS. Overlays do not take keys, so this opens it
-- through the AGS CLI instead of Ctrl+Shift+I.
hl.bind(secondMod .. " + I", hl.dsp.exec_cmd("/home/ping/.local/bin/ags inspect"))


-- Super+1..9 and Super+0 always exist, matching the dashboard pills.
for i = 1, 10 do
    hl.workspace_rule({
        workspace  = tostring(i),
        persistent = true,
    })
end

-- Switch workspaces with mainMod + [0-9]
-- Move active window to a workspace with mainMod + SHIFT + [0-9]
-- Super+0 is workspace 10, shown as "0" on the dashboard.
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key,             hl.dsp.focus({ workspace = i}))
    hl.bind(mainMod .. " + SHIFT + " .. key,     hl.dsp.window.move({ workspace = i }))
end

-- Scratchpad (special workspace "magic")
hl.bind(mainMod .. " + N",         hl.dsp.workspace.toggle_special("magic"))
hl.bind(mainMod .. " + SHIFT + N", hl.dsp.window.move({ workspace = "special:magic" }))

-- Lock the session. Shift+Super+L suspends.
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("/home/ping/.config/ags/scripts/lock.sh"))
hl.bind(secondMod .. " + L", hl.dsp.exec_cmd("systemctl suspend"))

-- Home widgets stay on the bottom layer, always mapped, never faded.
-- The F4 copy is a separate set on the overlay layer, above windows
-- and above a fullscreen window.
hl.layer_rule({
    name = "desk-still",
    match = { namespace = "^ags-desk$" },
    no_anim = true,
    animation = "fade",
})

hl.layer_rule({
    name = "desk-overlay",
    match = { namespace = "^ags-overlay$" },
    no_anim = true,
    animation = "fade",
    order = 100,
})

-- F4 toggles the overlay copy. Login starts with it off.
-- The flag lives in the runtime dir so a Hyprland reload keeps the
-- choice, and a reboot starts over with the overlay off.
local deskStatePath = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/desk-overlay"

local function deskRequest(arg)
    return "/home/ping/.local/bin/ags request " .. arg .. " >/dev/null 2>&1"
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

-- A real fullscreen window (not maximized) makes Hyprland map a new
-- bottom-layer surface at alpha 0, and that alpha never comes back.
local function anyFullscreen()
    local ok, wins = pcall(hl.get_windows)
    if not ok or type(wins) ~= "table" then return false end
    for _, w in pairs(wins) do
        local readOk, fs = pcall(function() return w.fullscreen end)
        if readOk and fs == 2 then return true end
    end
    return false
end

-- follow_mouse stays at 2, so a click is what gives keyboard focus.
-- A window sitting on top of a fullscreen window is also floating, and
-- that pair does not count as a float/tile change, so hover never
-- focuses it. While any window is fullscreen, allow that hover.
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
    -- F4 owns this copy, including while a window is fullscreen.
    -- The overlay layer is above that window. The home set is not touched.
    local arg = readDeskRaised() and "overlay-on" or "overlay-off"
    hl.dispatch(hl.dsp.exec_cmd(deskRequest(arg)))
end

local function showHome()
    -- Map the home set once, and only while nothing is fullscreen.
    -- Mapping it during fullscreen leaves the surface at alpha 0.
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

-- AGS is still compiling when Hyprland's first timer used to fire, so the
-- permanent copy never got mapped. Wait until AGS says it is up and nothing
-- is fullscreen, then map the home set. The overlay copy stays off on boot.
local agsReadyPath = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/ags-ready"
local function bootDesk(left)
    return function()
        local ready = io.open(agsReadyPath, "r")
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

-- Alt+Tab: Windows tap — last two windows on this desktop.
-- Super+Tab: Windows Task View — every window on every desktop.
hl.bind("ALT + TAB", hl.dsp.exec_cmd("/home/ping/.config/hypr/scripts/alt-tab.py"))
hl.bind("SUPER + TAB", hl.dsp.exec_cmd("/home/ping/.config/hypr/scripts/window-switcher.py"))

-- Scroll through existing workspaces with mainMod + scroll
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Super + click drag moves. Super + Shift + click drag resizes.
-- Floor the float size at the current window so the drag pickup cannot
-- scale a tiled window down and open a gap over the desk widgets.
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

-- Laptop multimedia keys for volume and LCD brightness
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("/home/ping/.config/ags/scripts/volume-key.sh up"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("/home/ping/.config/ags/scripts/volume-key.sh down"), { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("/home/ping/.config/ags/scripts/volume-key.sh mute"), { locked = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("/home/ping/.config/ags/scripts/mic-key.sh"), { locked = true })
hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd("/home/ping/.config/ags/scripts/brightness-key.sh up"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown",hl.dsp.exec_cmd("/home/ping/.config/ags/scripts/brightness-key.sh down"), { locked = true, repeating = true })

-- Requires playerctl
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("/home/ping/.config/ags/scripts/media-key.sh next"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("/home/ping/.config/ags/scripts/media-key.sh toggle"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("/home/ping/.config/ags/scripts/media-key.sh toggle"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("/home/ping/.config/ags/scripts/media-key.sh prev"), { locked = true })


--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

-- See https://wiki.hypr.land/configuring/core/rules/

-- Example window rules that are useful

local suppressMaximizeRule = hl.window_rule({
    -- Ignore maximize requests from all apps. You'll probably like this.
    name  = "suppress-maximize-events",
    match = { class = ".*" },

    suppress_event = "maximize",
})
-- suppressMaximizeRule:set_enabled(false)

-- Apps tile so two windows sit side by side. Super+F is real
-- fullscreen (no gaps). Empty-class XWayland helpers stay unmatched.

-- New GUI windows open floating and centered, about half the screen.
-- Super+H tiles them side by side.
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

-- If another float is already sitting at the same spawn spot, nudge this
-- one so the stack isn't a perfect overlay. If a window is already offset,
-- leave the new one centered.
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
    -- Fix some dragging issues with XWayland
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


-- Hyprland-run windowrule
hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },

    move  = "20 monitor_h-120",
    float = true,
})
