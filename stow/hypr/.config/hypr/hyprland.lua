----------------
---- THEME -----
----------------

package.loaded["theme"] = nil
require("theme")

------------------
---- MONITORS ----
------------------

local function is_lid_closed()
    if io and io.open then
        local f = io.open("/proc/acpi/button/lid/LID0/state", "r")
        if f then
            local s = f:read("*a") or ""
            f:close()
            return s:find("closed") ~= nil
        end
    end
    return false
end

local lid_closed = is_lid_closed()

hl.monitor({
    output   = "HDMI-A-1",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

if lid_closed then
    hl.monitor({
        output   = "macintosh",
        mode     = "2560x1600@60",
        position = "0x0",
        scale    = 2,
    })
    hl.monitor({
        output   = "eDP-1",
        disabled = true,
    })
else
    hl.monitor({
        output   = "eDP-1",
        mode     = "3200x1800@60",
        position = "0x0",
        scale    = 2,
    })
    hl.monitor({
        output   = "macintosh",
        mode     = "3200x1800@60",
        position = "auto",
        scale    = 2,
        mirror   = "eDP-1",
    })
end

---------------------
---- MY PROGRAMS ----
---------------------

local terminal    = "kitty"
local menu        = 'rofi -show drun -run-command "uwsm-app -- {cmd}"'
local fileManager = "nautilus"

-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

hl.env("SHELL", "/usr/bin/zsh")
hl.env("XCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("XCURSOR_SIZE", "19")
hl.env("XCOMPOSEFILE", "/home/dan/.XCompose")
hl.env("XMODIFIERS", "@im=fcitx")

-------------------
---- AUTOSTART ----
-------------------

hl.on("hyprland.start", function()
    hl.dispatch(hl.dsp.focus({ monitor = "eDP-1" }))
    hl.exec_cmd("hyprctl setcursor Bibata-Modern-Ice 19")
    hl.exec_cmd("~/dotfiles/scripts/dynamite-session.sh")
    hl.exec_cmd("pkill -f hypr-max-windows.py; ~/dotfiles/scripts/hypr-max-windows.py")
    hl.exec_cmd("systemctl --user enable --now hypr-touch-gestures.service")
    hl.exec_cmd("systemctl --user enable --now hypridle.service")
    -- Disabled so boot goes straight to desktop without a password prompt:
    -- hl.exec_cmd("uwsm app -- hyprlock -c ~/.config/hypr/hyprlock_init.conf")
end)

-----------------------
---- LOOK AND FEEL ----
-----------------------

hl.config({
    cursor = {
        no_hardware_cursors = false,
        hide_on_touch       = true,
    },
})

-- Decoration, borders, blur, animations and misc are configured in theme.lua

-- Extra top breathing room between the screen edge (Dynamite island / tucked clock) and windows.
-- Kept here (after the theme) so it survives theme switches.
hl.config({
    general = {
        gaps_in  = 2,
        gaps_out = { top = 31, right = 7, bottom = 7, left = 7 },
    },
})

---------------
---- INPUT ----
---------------

hl.config({
    input = {
        kb_layout  = "us, br",
        kb_variant = "intl,",
        kb_model   = "",
        kb_options = "grp:alt_shift_toggle",
        kb_rules   = "",

        follow_mouse = 1,
        sensitivity  = 0,

        touchpad = {
            natural_scroll = true,
        },

        touchdevice = {
            enabled = true,
            output  = "eDP-1",
        },
    },

    gestures = {
        workspace_swipe_touch = true,
    },
})

hl.device({
    name       = "libvirtualhid-keyboard",
    kb_options = "grp:alt_shift_toggle,altwin:swap_alt_win",
})

hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})

hl.gesture({
    fingers   = 3,
    direction = "up",
    action    = "fullscreen",
})

hl.gesture({
    fingers   = 3,
    direction = "down",
    action    = "float",
})

hl.gesture({
    fingers   = 4,
    direction = "up",
    action    = function()
        hl.exec_cmd("/usr/bin/quickshell ipc call overview open")
    end,
})

hl.gesture({
    fingers   = 4,
    direction = "down",
    action    = function()
        hl.exec_cmd("/usr/bin/quickshell ipc call overview close")
    end,
})

---------------------
---- KEYBINDINGS ----
---------------------

package.loaded["keybinds"] = nil
require("keybinds")({
    terminal    = terminal,
    menu        = menu,
    fileManager = fileManager,
})

--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

hl.window_rule({
    name           = "suppress-maximize-events",
    match          = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name = "fix-xwayland-drags",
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
    name    = "spotify-opacity",
    match   = { class = "^Spotify$" },
    opacity = "0.90",
})

hl.workspace_rule({
    workspace = "1",
    monitor   = lid_closed and "macintosh" or "eDP-1",
    default   = true,
})

hl.workspace_rule({
    workspace = "2",
    monitor   = "HDMI-A-1",
    default   = true,
})

hl.window_rule({
    name  = "float-share-picker",
    match = { class = "hyprland-share-picker" },
    float = true,
})

hl.layer_rule({
    name         = "dynamite-menubar-blur",
    match        = { namespace = "^dynamite-menubar$" },
    blur         = true,
    ignore_alpha = 0.01,
})

hl.layer_rule({
    name         = "dynamite-dock-blur",
    match        = { namespace = "^dynamite-dock$" },
    blur         = true,
    ignore_alpha = 0.05,
})

hl.layer_rule({
    name  = "dynamite-island-noblur",
    match = { namespace = "^dynamite-island$" },
    blur  = false,
})

hl.layer_rule({
    name         = "dynamite-overview-blur",
    match        = { namespace = "^dynamite-overview$" },
    blur         = true,
    ignore_alpha = 0.15,
})
