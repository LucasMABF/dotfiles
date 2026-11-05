------------------
---- MONITORS ----
------------------

local laptop = "eDP-1"
local external = "HDMI-A-1"

hl.monitor({
	output = external,
})

hl.monitor({
	output = laptop,
	position = "auto-left",
})

hl.workspace_rule({ workspace = "1", monitor = laptop, default = true })
hl.workspace_rule({ workspace = "2", monitor = external, default = true })

hl.config({ cursor = { default_monitor = laptop } })

-------------------
---- AUTOSTART ----
-------------------

hl.on("hyprland.start", function()
	hl.exec_cmd("uwsm app -- awww-daemon")
	hl.exec_cmd("uwsm app -- wl-paste --type text --watch cliphist store")
	hl.exec_cmd("uwsm app -- wl-paste --type image --watch cliphist store")
	hl.exec_cmd("uwsm app -- hyprlock -c ~/.config/hypr/hyprlock_init.conf")
end)

-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

-- moved to suggested uwsm location

-----------------------
----- PERMISSIONS -----
-----------------------

hl.config({
	ecosystem = {
		enforce_permissions = true,
	},
})

hl.permission({ binary = "/usr/(bin|local/bin)/grim", type = "screencopy", mode = "allow" }) -- used by hyprshot
hl.permission({ binary = "/usr/(bin|local/bin)/hyprpicker", type = "screencopy", mode = "allow" })
hl.permission({ binary = "/usr/(bin|local/bin)/hyprlock", type = "screencopy", mode = "allow" }) -- blurred screenshot background
-- Screen sharing (OBS, browsers) goes through the portal
hl.permission({ binary = "/usr/(lib|libexec|lib64)/xdg-desktop-portal-hyprland", type = "screencopy", mode = "allow" })
-- TODO: NixOS host has no /usr paths; needs /nix/store regexes (wiki suggests lib.escapeRegex from Nix)

-----------------------
---- LOOK AND FEEL ----
-----------------------

require("look")

---------------
---- INPUT ----
---------------

hl.config({
	input = {
		kb_layout = "br",
		kb_variant = "",
		kb_model = "",
		kb_options = "grp:alt_shift_toggle",
		kb_rules = "",

		follow_mouse = 1,

		sensitivity = 0, -- -1.0 - 1.0, 0 means no modification.

		touchpad = {
			natural_scroll = true,
		},
	},
})

hl.config({
	cursor = {
		no_hardware_cursors = true, -- NVIDIA cursor issues
	},
})

hl.gesture({
	fingers = 3,
	direction = "horizontal",
	action = "workspace",
})

---------------------
---- KEYBINDINGS ----
---------------------

require("keybinds")

--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

hl.window_rule({
	-- Ignore maximize requests from all apps. You'll probably like this.
	name = "suppress-maximize-events",
	match = { class = ".*" },

	suppress_event = "maximize",
})

hl.window_rule({
	-- Fix some dragging issues with XWayland
	name = "fix-xwayland-drags",
	match = {
		class = "^$",
		title = "^$",
		xwayland = true,
		float = true,
		fullscreen = false,
		pin = false,
	},

	no_focus = true,
})

hl.window_rule({
	name = "kitty-opacity",
	match = { class = "^kitty$" },

	opacity = "0.96",
})

hl.window_rule({
	name = "spotify-opacity",
	match = { class = "^Spotify$" },

	opacity = "0.90",
})

hl.window_rule({
	name = "float-share-picker",
	match = { class = "hyprland-share-picker" },

	float = true,
})
