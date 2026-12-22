local c = require("cfg.vars").c

local function win(match, props)
    props.match = match
    hl.window_rule(props)
end

local function layer(ns, props)
    props.match = { namespace = ns }
    hl.layer_rule(props)
end

win({ class = "^(org.kde.dolphin)$", title = "^(Progress Dialog)$" }, { float = true })
win({ class = "^(org.kde.dolphin)$", title = "^(Copying)$" },         { float = true })
win({ class = "^(org.kde.polkit-kde-authentication-agent-1)$" },      { float = true })
win({ class = "^(hyprpolkitagent)$" }, { float = true, center = true })

win({ title = "^(Picture-in-Picture)$" }, { float = true, pin = true })

layer("rofi", { blur = true, ignore_alpha = 0.8 })

win({ class = "^(xwaylandvideobridge)$" }, { opacity = "0.0 override" })

layer("^(qs-bar)$", { blur = true, ignore_alpha = 0.55 })

layer("^(qs-notifications|qs-osd)$", { blur = true, ignore_alpha = 0.45 })

layer("^(qs-launcher|qs-clipboard|qs-wallpapers|qs-audio|qs-power|qs-net)$", { blur = true, ignore_alpha = 0.60 })

layer("^(qs-overview)$", { blur = true, ignore_alpha = 0.50 })

layer("^(qs-flash)$", { no_anim = true })

layer("^(selection|hyprpicker)$", { no_anim = true })

win({ class = "^(kitty)$" }, { border_color = c.accent .. " rgba(00000000)", border_size = 1 })

win({ class = "^(yazi)$" }, { float = true, center = true, size = "1280 820" })

layer("^(qs-settings|qs-calendar|qs-media|qs-eq|qs-files|qs-guide|qs-keys|qs-notifcenter|qs-print|qs-timer|qs-islandsettings|qs-quick|qs-polkit)$",
    { blur = true, ignore_alpha = 0.80 })

win({ class = "^(rosa-term)$" }, { float = true, no_anim = true, border_size = 0, no_shadow = true })

win({ class = "^(rosa-update)$" }, { float = true, center = true, size = "820 560" })

win({ class = "^(chrome|chromium)-.*f-lens.*$" }, { float = true, center = true, size = "1120 780" })

win({ class = "^(steam_app_\\d+|arma3_x64\\.exe|arma3)$" }, { immediate = true, idle_inhibit = "fullscreen" })

layer("^(awww-daemon|swww-daemon)$", { order = 2 })
layer("^(qs-livewall)$", { order = 1, no_anim = true })
layer("^(qs-explorer|qs-pocket|qs-drops|qs-livetext|qs-glass|qs-dropterm|qs-melt|qs-call)$", { no_anim = true })
layer("^(qs-bye|qs-greeting)$", { no_anim = true })
layer("^(qs-film)$", { order = -50 })

return { win = win, layer = layer }
