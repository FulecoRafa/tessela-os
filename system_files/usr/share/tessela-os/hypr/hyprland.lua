-- tessela-os — the Tessela desktop's Hyprland configuration
-- https://wiki.hypr.land/Configuring/Start/
-- From fuleco-shell (dotfiles/hypr), with Quickshell replaced by
-- adwaita-shell. tessela-session uses ~/.config/hypr/hyprland.lua when there
-- is one; to change this, start from a copy:
--   cp -r /usr/share/tessela-os/hypr ~/.config/hypr
--   require("binds")      keybindings
--   require("rules")      window / layer rules
--   require("colors")     the palette (fuleco-shell's themes/hypr/colors.lua)

local c = require("colors")

------------------
---- MONITORS ----
------------------

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

-------------------
---- AUTOSTART ----
-------------------

hl.on("hyprland.start", function()
    -- adwaita-shell and the polkit agent, as user units (tessela-session.target)
    hl.exec_cmd("/usr/libexec/tessela-os/session-start")
    -- The wallpaper chosen in GNOME's Settings, with hyprpaper
    hl.exec_cmd("/usr/libexec/tessela-os/wallpaper")
    -- Notification popups: adwaita-shell keeps the history, not the popups yet.
    -- ~/.config/mako/config wins over the image's.
    hl.exec_cmd("sh -c '[ -f \"${XDG_CONFIG_HOME:-$HOME/.config}/mako/config\" ] && exec mako || exec mako -c /usr/share/tessela-os/mako/config'")
    hl.exec_cmd("hypridle -c /usr/share/tessela-os/hypr/hypridle.conf")
    -- Clipboard history for SUPER+SHIFT+V
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
end)

-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

hl.env("XCURSOR_SIZE",    "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")

-----------------------
---- LOOK AND FEEL ----
-----------------------

hl.config({
    general = {
        gaps_in     = 4,
        gaps_out    = 8,
        border_size = 2,
        col = {
            active_border   = { colors = { c.accent, c.accent2 }, angle = 45 },
            inactive_border = c.surface0,
        },
        resize_on_border = true,
        layout = "dwindle",
    },

    decoration = {
        rounding       = 8,
        rounding_power = 2,
        active_opacity   = 1.0,
        inactive_opacity = 0.95,
        shadow = {
            enabled      = true,
            range        = 12,
            render_power = 3,
            color        = 0xcc000000,
        },
        blur = {
            enabled         = true,
            size            = 6,
            passes          = 2,
            new_optimizations = true,
            xray            = false,
        },
    },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
        -- A tessela intent shows the app it opened (tessela's README)
        focus_on_activate       = true,
    },

    input = {
        -- GNOME's two sources on this machine; SUPER+SPACE switches
        kb_layout    = "us,us",
        kb_variant   = ",intl",
        follow_mouse = 1,
        sensitivity  = 0,
        touchpad = {
            natural_scroll    = true,
            disable_while_typing = true,
        },
    },

    dwindle = {
        preserve_split = true,
        smart_split    = false,
    },
})

--------------------
---- ANIMATIONS ----
--------------------

hl.curve("smooth",       { type = "bezier", points = { {0.05, 0.9}, {0.1, 1.05} } })
hl.curve("almostLinear", { type = "bezier", points = { {0.5, 1}, {0.6, 1} } })
hl.curve("quick",        { type = "bezier", points = { {0.15, 0}, {0.1, 1} } })

hl.animation({ leaf = "global",        enabled = true, speed = 10,   bezier = "default" })
hl.animation({ leaf = "windows",       enabled = true, speed = 5,    bezier = "smooth" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 4,    bezier = "smooth",       style = "slide" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 4,    bezier = "almostLinear", style = "popin 80%" })
hl.animation({ leaf = "fade",          enabled = true, speed = 5,    bezier = "almostLinear" })
hl.animation({ leaf = "layers",        enabled = true, speed = 4,    bezier = "smooth" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 3,    bezier = "smooth",       style = "slide" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 3,    bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 5,    bezier = "smooth",       style = "slidevert" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 4,    bezier = "smooth",       style = "slidevert" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 4,    bezier = "almostLinear", style = "slidevert" })

---------------------
---- KEYBINDINGS ----
---------------------

require("binds")

--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

require("rules")
