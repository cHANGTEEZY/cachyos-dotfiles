-- 43PR Hyprland rice (https://github.com/43PR/dotfiles)
-- This is the only Hyprland config. HyprMod overlay is not loaded.
-- Machine-specific apps, monitor, input, and keybinds are kept.

---- APPS / HARDWARE ----

mainMod      = "SUPER"
TERMINAL     = "alacritty"
FILE_MANAGER = "dolphin"
BROWSER      = "brave"
EDITOR       = "gnome-text-editor --new-window"
CALCULATOR   = "gnome-calculator"
terminal     = TERMINAL
fileManager  = FILE_MANAGER
browser      = BROWSER
menu         = os.getenv("HOME") .. "/.config/hypr/scripts/commandspace.sh"

MONITOR1 = "DP-1"
PRIMARY_MONITOR = MONITOR1
NUM_WPM = 9

---- MONITOR ----

hl.monitor({
    output    = MONITOR1,
    mode      = "2560x1440@170",
    position  = "0x0",
    scale     = "1",
})

-- A layout saved from the Control Center's Display page replaces the one above.
-- Delete modules/monitors.lua to go back to these values.
pcall(require, "modules.monitors")

---- ENVIRONMENT ----

-- Qt apps (Dolphin) take their palette from qt6ct, which the shell's themes write.
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")

---- AUTOSTART ----

hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd --all")
    -- Liquid glass shell (dock, launcher, notifications, edge light).
    -- The previous waybar and quickshell panels are not started with it.
    hl.exec_cmd("qs -c liquid-glass")
    hl.exec_cmd("awww-daemon")
    hl.exec_cmd("hypridle")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    hl.exec_cmd("xhost +SI:localuser:root")
end)

---- INPUT ----

hl.config({
    input = {
        follow_mouse = 1,
        sensitivity = -0.3,
        accel_profile = "flat",
        touchpad = {
            natural_scroll = false,
            tap_to_click = true,
        },
    },
})

hl.gesture({ fingers = 4, direction = "horizontal", action = "workspace" })
hl.gesture({ fingers = 3, direction = "down",       action = "close" })
hl.gesture({ fingers = 3, direction = "up",         action = "fullscreen" })
hl.gesture({ fingers = 3, direction = "left",       action = "float" })

---- LOOK AND FEEL ----
-- Liquid glass: hairline borders, wallpaper blur, and the shell's spring
-- motion. Colours come from the current rice palette (scheme/current.lua),
-- written through by the shell as modules/theme_colors.lua.

local m3 = require("modules.m3colors")
-- Accent ring on the focused window only. Unfocused windows stay borderless,
-- and the drop shadow stays off so it cannot read as a white shine.
local active_border_color = { colors = { "rgba(" .. m3.primary .. "aa)" } }
local inactive_border_color = "rgba(00000000)"

hl.config({
    general = {
        gaps_in = 3,
        gaps_out = 6,
        border_size = 2,
        col = {
            active_border = active_border_color,
            inactive_border = inactive_border_color,
        },
        extend_border_grab_area = 8,
        resize_on_border = true,
        hover_icon_on_border = true,
        allow_tearing = false,
        layout = "dwindle",
    },
    decoration = {
        rounding = m3.rounding or 16,
        rounding_power = 2,
        dim_special = 0.3,
        active_opacity = 1,
        inactive_opacity = 1,
        fullscreen_opacity = 1,
        shadow = { enabled = false },
        blur = {
            enabled = true,
            size = 10,
            passes = 3,
            vibrancy = 0.16,
        },
    },
    animations = { enabled = true },
    group = {
        col = {
            border_active = active_border_color,
            border_inactive = inactive_border_color,
        },
    },
})

hl.curve("m3Standard", { type = "bezier", points = { { 0.2, 0 }, { 0, 1 } } })
hl.curve("m3StandardAccelerate", { type = "bezier", points = { { 0.3, 0 }, { 1, 1 } } })
hl.curve("m3StandardDecelerate", { type = "bezier", points = { { 0, 0 }, { 0, 1 } } })
hl.curve("m3EmphasizedAccelerate", { type = "bezier", points = { { 0.3, 0 }, { 0.8, 0.15 } } })
hl.curve("m3EmphasizedDecelerate", { type = "bezier", points = { { 0.05, 0.7 }, { 0.1, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
-- Stiff and lightly damped so motion arrives and settles instead of floating.
hl.curve("m3Spring", { type = "spring", mass = 1, stiffness = 280, dampening = 26 })

hl.animation({ leaf = "global", enabled = true, speed = 5, bezier = "default" })
hl.animation({ leaf = "border", enabled = true, speed = 2.4, bezier = "m3Standard" })
hl.animation({ leaf = "windows", enabled = true, speed = 2.2, spring = "m3Spring" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 1.8, spring = "m3Spring", style = "popin 90%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.1, bezier = "m3EmphasizedAccelerate", style = "popin 87%" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 1.1, bezier = "m3StandardDecelerate" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 0.9, bezier = "m3StandardAccelerate" })
hl.animation({ leaf = "fade", enabled = true, speed = 1.5, bezier = "m3Standard" })
hl.animation({ leaf = "layers", enabled = true, speed = 2.0, bezier = "m3StandardDecelerate" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 2.0, bezier = "m3EmphasizedDecelerate", style = "fade" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 1.0, bezier = "m3EmphasizedAccelerate", style = "fade" })
hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 1.0, bezier = "m3StandardDecelerate" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 0.8, bezier = "m3StandardAccelerate" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 1.6, spring = "m3Spring", style = "slidefade 12%" })
hl.animation({ leaf = "workspacesIn", enabled = true, speed = 1.6, spring = "m3Spring", style = "slidefade 12%" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 1.6, spring = "m3Spring", style = "slidefade 12%" })
hl.animation({ leaf = "zoomFactor", enabled = true, speed = 3.2, bezier = "m3Standard" })

hl.config({
    dwindle = {
        preserve_split = true,
        force_split = 2,
    },
})
hl.config({
    master = { new_status = "master" },
})

hl.config({
    misc = {
        background_color = "rgb(000000)",
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        vrr = 3,
        allow_session_lock_restore = true,
        session_lock_xray = false,
        focus_on_activate = true,
        middle_click_paste = false,
    },
    cursor = {
        hide_on_key_press = true,
        warp_on_change_workspace = 1,
        -- NVIDIA reimports a GPU cursor buffer on big commits such as
        -- fullscreen. A CPU buffer stays on the hardware plane without that.
        use_cpu_buffer = 1,
    },
    xwayland = {
        force_zero_scaling = true,
    },
    ecosystem = {
        no_update_news = true,
        no_donation_nag = true,
    },
})

---- SPLIT-OUT FILES ----

require("keybinds")
require("rules")

-- HyprMod managed settings
require("hyprland-gui")

-- Keep the liquid-glass border after HyprMod, which sets its own border size and color.
hl.config({
    general = {
        gaps_in = 3,
        gaps_out = 6,
        border_size = 2,
        resize_on_border = true,
        col = {
            active_border = active_border_color,
            inactive_border = inactive_border_color,
        },
    },
    decoration = {
        rounding = m3.rounding or 16,
        shadow = { enabled = false },
        blur = { enabled = true, size = 10, passes = 3, vibrancy = 0.16 },
    },
    -- 0.57 defaults cm_auto_hdr to on. Chromium (and other fullscreen
    -- clients) advertise HDR even for SDR content, so F11 / Super+F /
    -- YouTube fullscreen modesets the M27Q into HDR and back. That
    -- modeset is the one-second flicker. Stay in SDR unless HDR is set
    -- explicitly on the monitor.
    --
    -- The shorter blink after that is the monitor reacting to a content
    -- type infoframe (movie/game picture mode) and a CTM fade. Don't
    -- send the infoframe, and don't fade the color matrix.
    render = {
        cm_auto_hdr = 0,
        send_content_type = false,
        ctm_animation = 0,
    },
})
