---------------------
---- KEYBINDINGS ----
---------------------

return function(programs)
    local mainMod     = "SUPER"
    local terminal    = programs.terminal or "kitty"
    local fileManager = programs.fileManager or "nautilus"
    local fallbackMenu = programs.menu or 'rofi -show drun -run-command "uwsm-app -- {cmd}"'
    local qsCmd       = "/usr/bin/quickshell"
    local ctlCmd      = "~/dotfiles/scripts/dynamite-ctl"

    -- Core Applications
    hl.bind(mainMod .. " + RETURN",         hl.dsp.exec_cmd("uwsm-app -- " .. terminal))
    hl.bind(mainMod .. " + E",              hl.dsp.exec_cmd("uwsm-app -- " .. fileManager))
    hl.bind(mainMod .. " + B",              hl.dsp.exec_cmd("uwsm-app -- /home/dan/.local/bin/zen-browser"))
    hl.bind(mainMod .. " + A",              hl.dsp.exec_cmd("uwsm-app -- /home/dan/.local/bin/antigravity --ozone-platform=wayland --enable-wayland-ime"))
    hl.bind(mainMod .. " + S",              hl.dsp.exec_cmd("/home/dan/dotfiles/scripts/focus-or-launch-spotify.sh"))
    hl.bind(mainMod .. " + X",              hl.dsp.window.close())
    hl.bind(mainMod .. " + F",              hl.dsp.window.float({ action = "toggle" }))
    hl.bind(mainMod .. " + G",              hl.dsp.window.pseudo())
    hl.bind(mainMod .. " + T",              hl.dsp.layout("togglesplit"))

    -- Dynamite Dynamic Island Surfaces (with graceful Rofi fallback for launcher)
    hl.bind(mainMod .. " + SPACE",          hl.dsp.exec_cmd(fallbackMenu))
    hl.bind(mainMod .. " + TAB",            hl.dsp.exec_cmd(qsCmd .. " ipc call overview toggle"))
    hl.bind(mainMod .. " + R",              hl.dsp.exec_cmd("rofi -show run -run-command 'uwsm-app -- {cmd}'"))
    hl.bind("XF86Search",                   hl.dsp.exec_cmd(fallbackMenu))
    hl.bind(mainMod .. " + I",              hl.dsp.exec_cmd(qsCmd .. " ipc call island toggle"))
    hl.bind(mainMod .. " + D",              hl.dsp.exec_cmd(qsCmd .. " ipc call downloads toggle"))
    hl.bind(mainMod .. " + N",              hl.dsp.exec_cmd(qsCmd .. " ipc call island reveal"))
    hl.bind(mainMod .. " + C",              hl.dsp.exec_cmd(qsCmd .. " ipc call island calendar"))
    hl.bind(mainMod .. " + COMMA",          hl.dsp.exec_cmd("uwsm-app -- /home/dan/.local/bin/dynamite-settings"))
    hl.bind(mainMod .. " + SHIFT + T",      hl.dsp.exec_cmd(qsCmd .. " ipc call island themes"))

    -- Display Switch / Screen Share Key (F8 / XF86Display & SUPER + P)
    hl.bind("XF86Display",                  hl.dsp.exec_cmd("/home/dan/dotfiles/scripts/display-switch.sh"))
    hl.bind(mainMod .. " + P",              hl.dsp.exec_cmd("/home/dan/dotfiles/scripts/display-switch.sh"))
    hl.bind(mainMod .. " + SHIFT + W",      hl.dsp.exec_cmd(qsCmd .. " ipc call island wallpapers"))

    -- Utilities & Session
    hl.bind(mainMod .. " + V",              hl.dsp.exec_cmd("cliphist list | rofi -dmenu | cliphist decode | wl-copy && wtype -M ctrl -P v -m ctrl"))
    hl.bind(mainMod .. " + PERIOD",         hl.dsp.exec_cmd("/home/dan/dotfiles/scripts/emoji-picker.sh"))
    hl.bind(mainMod .. " + L",              hl.dsp.exec_cmd("pidof hyprlock >/dev/null || hyprlock"))
    hl.bind(mainMod .. " + SHIFT + L",      hl.dsp.exec_cmd("pidof hyprlock >/dev/null || hyprlock"))
    hl.bind(mainMod .. " + CTRL + ESCAPE",  hl.dsp.exec_cmd("uwsm stop"), { release = true })
    hl.bind(mainMod .. " + SHIFT + ESCAPE", hl.dsp.exec_cmd("poweroff"))

    -- Screenshots & Screen Recording
    hl.bind("PRINT",                        hl.dsp.exec_cmd("/home/dan/dotfiles/scripts/screenshot.sh full"))
    hl.bind("SHIFT + PRINT",                hl.dsp.exec_cmd("/home/dan/dotfiles/scripts/screenshot.sh region"))
    hl.bind("CTRL + PRINT",                 hl.dsp.exec_cmd("/home/dan/dotfiles/scripts/screenshot.sh annotate"))
    hl.bind(mainMod .. " + SHIFT + P",      hl.dsp.exec_cmd("/home/dan/dotfiles/scripts/screenshot.sh annotate"))
    hl.bind(mainMod .. " + SHIFT + R",      hl.dsp.exec_cmd("/home/dan/dotfiles/scripts/screenrecord.sh full"))
    hl.bind(mainMod .. " + CTRL + R",       hl.dsp.exec_cmd("/home/dan/dotfiles/scripts/screenrecord.sh region"))

    -- Focus Movement (Arrows + Vim H/J/K/L)
    hl.bind(mainMod .. " + left",           hl.dsp.focus({ direction = "left" }))
    hl.bind(mainMod .. " + right",          hl.dsp.focus({ direction = "right" }))
    hl.bind(mainMod .. " + up",             hl.dsp.focus({ direction = "up" }))
    hl.bind(mainMod .. " + down",           hl.dsp.focus({ direction = "down" }))

    hl.bind(mainMod .. " + H",              hl.dsp.focus({ direction = "left" }))
    hl.bind(mainMod .. " + K",              hl.dsp.focus({ direction = "up" }))
    hl.bind(mainMod .. " + J",              hl.dsp.focus({ direction = "down" }))

    -- Switch Workspaces [1..8]
    for i = 1, 8 do
        hl.bind(mainMod .. " + " .. i, hl.dsp.focus({ workspace = i }))
    end

    -- Move Active Window to Workspace [1..8] (SUPER + SHIFT + [1..8])
    for i = 1, 8 do
        hl.bind(mainMod .. " + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }))
    end

    -- Special Workspace (Scratchpad)
    hl.bind(mainMod .. " + 0", hl.dsp.workspace.toggle_special("magic"))

    -- Move Window Submap (SUPER + M -> 1..8 / S)
    hl.bind(mainMod .. " + M", hl.dsp.submap("move"))
    hl.bind(mainMod .. " + CTRL + Z", hl.dsp.exec_cmd("/home/dan/dotfiles/scripts/freeze-bg.sh"))

    hl.define_submap("move", function()
        for i = 1, 8 do
            local key = tostring(i)
            hl.bind(key, hl.dsp.window.move({ workspace = i }))
        end
        hl.bind("S", hl.dsp.window.move({ workspace = "special:magic" }))
        hl.bind("catchall", hl.dsp.submap("reset"))
    end)

    -- Minimize / Restore Helpers
    hl.bind(mainMod .. " + MINUS", function()
        hl.dispatch(hl.dsp.window.move({ workspace = "special:magic" }))
        hl.dispatch(hl.dsp.workspace.toggle_special("magic"))
    end)

    hl.bind(mainMod .. " + EQUAL", function()
        hl.dispatch(hl.dsp.workspace.toggle_special("minimize"))
        hl.dispatch(hl.dsp.window.move({ workspace = "+0" }))
        hl.dispatch(hl.dsp.workspace.toggle_special("minimize"))
        hl.dispatch(hl.dsp.window.move({ workspace = "special:minimize" }))
        hl.dispatch(hl.dsp.workspace.toggle_special("minimize"))
    end)

    -- Maximize & Fullscreen
    hl.bind(mainMod .. " + BACKSPACE",    hl.dsp.window.fullscreen({ mode = "maximized" }))
    hl.bind(mainMod .. " + BRACKETRIGHT", hl.dsp.window.fullscreen())

    -- Scroll Workspaces & Mouse Drag/Resize
    hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
    hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))
    hl.bind(mainMod .. " + mouse:272",  hl.dsp.window.drag(),   { mouse = true })
    hl.bind(mainMod .. " + mouse:273",  hl.dsp.window.resize(), { mouse = true })

    -- Hardware Volume & Brightness Keys (integrated with Dynamite OSD)
    hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd(ctlCmd .. " volume step +5"),     { locked = true, repeating = true })
    hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd(ctlCmd .. " volume step -5"),     { locked = true, repeating = true })
    hl.bind("XF86AudioMute",         hl.dsp.exec_cmd(ctlCmd .. " volume mute"),        { locked = true, repeating = true })
    hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd(ctlCmd .. " volume mic-mute"),    { locked = true, repeating = true })
    hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd(ctlCmd .. " brightness step +8"), { locked = true, repeating = true })
    hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(ctlCmd .. " brightness step -8"), { locked = true, repeating = true })

    -- Media Playback Keys
    hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
    hl.bind("XF86Mail",       hl.dsp.exec_cmd("playerctl next"),       { locked = true })
    hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
    hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
    hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })
    hl.bind("XF86HomePage",   hl.dsp.exec_cmd("playerctl previous"),   { locked = true })

    -- Laptop Lid Switch (Always-On Homelab Mode: virtual macintosh display for Sunshine + lock, never suspend)
    hl.bind("switch:on:Lid Switch",  hl.dsp.exec_cmd("/home/dan/dotfiles/scripts/lid-handler.sh close"), { locked = true })
    hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd("/home/dan/dotfiles/scripts/lid-handler.sh open"),  { locked = true })
end
