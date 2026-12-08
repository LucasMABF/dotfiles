-- Static Stow-managed theme loader (mutable generated palette lives in XDG_STATE_HOME/dynamite/current/)
local home = (os and os.getenv and os.getenv("HOME")) or "/home/dan"
local state_home = (os and os.getenv and os.getenv("XDG_STATE_HOME")) or (home .. "/.local/state")
local fn = loadfile and loadfile(state_home .. "/dynamite/current/hypr-theme.lua")
if fn then
    return fn()
end
return {}
