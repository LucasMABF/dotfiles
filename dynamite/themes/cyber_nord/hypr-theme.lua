-- Generated from cyber_nord/theme.json — Dynamite Desktop (Cyber Nord)

local colors = {
    accent        = "rgb(25c6e8)",
    accent2       = "rgb(00d6ff)",
    inactive      = "rgb(324359)",
    bg            = "rgb(0c1117)",
    surface       = "rgb(121922)",
    text          = "rgb(e2e2e2)",
    error         = "rgb(e06c75)",
    warning       = "rgb(ffd580)",
    success       = "rgb(98c379)",
}

hl.config({
    general = {
        gaps_in     = 5,
        gaps_out    = 14,
        border_size = 2,

        col = {
            active_border   = { colors = { colors.accent, colors.accent2 }, angle = 45 },
            inactive_border = colors.inactive,
        },

        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding         = 14,
        rounding_power   = 2,
        active_opacity   = 1.0,
        inactive_opacity = 1.0,

        shadow = {
            enabled      = true,
            range        = 12,
            render_power = 3,
            color        = "rgba(00000077)",
        },

        blur = {
            enabled           = true,
            size              = 5,
            passes            = 1,
            xray              = true,
            ignore_opacity    = true,
            new_optimizations = true,
            vibrancy          = 0.16,
        },
    },

    animations = {
        enabled = true,
    },

    dwindle = {
        preserve_split = true,
    },

    master = {
        new_status = "master",
    },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
    },

    debug = {
        vfr = true,
    },
})

hl.curve("easeOutQuint",   { type = "bezier", points = { {0.22, 1},    {0.36, 1} } })
hl.curve("easeInOutCubic", { type = "bezier", points = { {0.65, 0.05}, {0.36, 1} } })
hl.curve("linear",         { type = "bezier", points = { {0, 0},       {1, 1}    } })
hl.curve("almostLinear",   { type = "bezier", points = { {0.5, 0.5},   {0.75, 1} } })
hl.curve("quick",          { type = "bezier", points = { {0.15, 0},    {0.1, 1}  } })

hl.animation({ leaf = "global",        enabled = true, speed = 5,    bezier = "default" })
hl.animation({ leaf = "border",        enabled = true, speed = 2.8,  bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true, speed = 2.0,  bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 1.8,  bezier = "easeOutQuint", style = "popin 92%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 1.2,  bezier = "linear",       style = "popin 94%" })
hl.animation({ leaf = "fadeIn",        enabled = true, speed = 1.3,  bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 1.1,  bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true, speed = 1.8,  bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true, speed = 2.0,  bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 1.8,  bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 1.2,  bezier = "linear",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true, speed = 1.3,  bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.0,  bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 1.7,  bezier = "easeOutQuint", style = "slide" })

return colors
