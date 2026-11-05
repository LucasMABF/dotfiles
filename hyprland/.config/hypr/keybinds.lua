---------------------
---- MY PROGRAMS ----
---------------------

local terminal = "kitty"
local menu = 'rofi -show drun -run-command "uwsm-app -- {cmd}"'
local fileManager = "nautilus"
local browser = "firefox"

---------------------
---- KEYBINDINGS ----
---------------------

local mainMod = "SUPER" -- Sets "Windows" key as main modifier

hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd("uwsm-app -- " .. terminal))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd("uwsm-app -- " .. fileManager))
hl.bind(mainMod .. " + X", hl.dsp.window.close())
hl.bind(mainMod .. " + SHIFT + ESCAPE", hl.dsp.exec_cmd("poweroff"))
hl.bind(mainMod .. " + CTRL + ESCAPE", hl.dsp.exec_cmd("uwsm stop"), { release = true })
hl.bind(mainMod .. " + F", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + SPACE", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + G", hl.dsp.window.pseudo()) -- dwindle
hl.bind(mainMod .. " + T", hl.dsp.layout("togglesplit")) -- dwindle
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd("uwsm-app -- " .. browser))
hl.bind(
	mainMod .. " + V",
	hl.dsp.exec_cmd("cliphist list | rofi -dmenu | cliphist decode | wl-copy && wtype -M ctrl -P v -m ctrl")
)
hl.bind(mainMod .. " + PERIOD", hl.dsp.exec_cmd("rofi -modi nerdy -show nerdy"))
hl.bind(mainMod .. " + N", hl.dsp.exec_cmd("swaync-client -t"))
hl.bind(mainMod .. " + SHIFT + T", hl.dsp.exec_cmd("~/dotfiles/scripts/rofi_theme_switcher.sh"))
hl.bind(mainMod .. " + SHIFT + W", hl.dsp.exec_cmd("~/dotfiles/scripts/rofi_wallpaper_switcher.sh"))

hl.bind("PRINT", hl.dsp.exec_cmd("hyprshot -m output --clipboard-only"))
hl.bind("SHIFT + PRINT", hl.dsp.exec_cmd("hyprshot -m region --clipboard-only"))
hl.bind("CTRL + PRINT", hl.dsp.exec_cmd("hyprshot -m output -o ~/Pictures/screenshots"))
hl.bind("CTRL + SHIFT + PRINT", hl.dsp.exec_cmd("hyprshot -m region -o ~/Pictures/screenshots"))

hl.bind(mainMod .. " + SHIFT + L", hl.dsp.exec_cmd("hyprlock"))

-- Move focus with mainMod + arrow keys or vim keys
local directions = {
	left = { "left", "H" },
	right = { "right", "L" },
	up = { "up", "K" },
	down = { "down", "J" },
}
for direction, keys in pairs(directions) do
	for _, key in ipairs(keys) do
		hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ direction = direction }))
	end
end

-- Switch workspaces with mainMod + [0-9]
for i = 1, 10 do
	local key = i % 10 -- 10 maps to key 0
	hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
end

-- Special workspace (scratchpad)
hl.bind(mainMod .. " + S", hl.dsp.workspace.toggle_special("magic"))

-- Move active window: mainMod + M, then [0-9] or S. Leaves the submap after one move, any other key also leaves it.
hl.bind(mainMod .. " + M", hl.dsp.submap("move"))
hl.define_submap("move", "reset", function()
	for i = 1, 10 do
		local key = i % 10 -- 10 maps to key 0
		hl.bind(tostring(key), hl.dsp.window.move({ workspace = i }))
	end
	hl.bind("S", hl.dsp.window.move({ workspace = "special:magic" }))

	hl.bind("catchall", hl.dsp.submap("reset"))
end)

-- Minimize multiple
hl.bind(mainMod .. " + MINUS", function()
	hl.dispatch(hl.dsp.window.move({ workspace = "special:magic" }))
	hl.dispatch(hl.dsp.workspace.toggle_special("magic"))
end)

-- Minimize and bring back one
hl.bind(mainMod .. " + EQUAL", function()
	hl.dispatch(hl.dsp.workspace.toggle_special("minimize"))
	hl.dispatch(hl.dsp.window.move({ workspace = "+0" }))
	hl.dispatch(hl.dsp.workspace.toggle_special("minimize"))
	hl.dispatch(hl.dsp.window.move({ workspace = "special:minimize" }))
	hl.dispatch(hl.dsp.workspace.toggle_special("minimize"))
end)

hl.bind(mainMod .. " + BACKSPACE", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }))
hl.bind(mainMod .. " + BRACKETRIGHT", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))

-- Scroll through existing workspaces with mainMod + scroll
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Laptop multimedia keys for volume and LCD brightness
local repeatLocked = { locked = true, repeating = true }
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 2 @DEFAULT_AUDIO_SINK@ 5%+"), repeatLocked)
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), repeatLocked)
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), repeatLocked)
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), repeatLocked)
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl s 10%+"), repeatLocked)
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl s 10%-"), repeatLocked)

-- Requires playerctl
local locked = { locked = true }
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), locked)
hl.bind("XF86Mail", hl.dsp.exec_cmd("playerctl next"), locked)
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), locked)
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), locked)
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), locked)
hl.bind("XF86HomePage", hl.dsp.exec_cmd("playerctl previous"), locked)

-- Lid close
hl.bind("switch:on:Lid Switch", function()
	hl.monitor({ output = "eDP-1", disabled = true })
end, locked)
hl.bind("switch:off:Lid Switch", function()
	hl.monitor({ output = "eDP-1", position = "auto-left", disabled = false })
end, locked)
