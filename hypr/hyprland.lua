-- Hyprland config (Lua, Hyprland 0.57+) — ported from hyprland.conf (hyprlang),
-- which was itself migrated from sway/config + wm-common/config.
-- Uses the hy3 plugin for i3-style tiling.
--   one-time setup:  hyprpm update && hyprpm add https://github.com/outfoxxed/hy3 && hyprpm enable hy3

local M        = "SUPER" -- main modifier
local dotfiles = os.getenv("HOME") .. "/Development/dotfiles"

-- Machine-specific config (monitors, session target, ...) — untracked.
-- Loads every ~/.config/hypr/local/*.lua (old *.conf files there must be ported too).
do
    local dir = os.getenv("HOME") .. "/.config/hypr/local"
    local ls = io.popen('ls "' .. dir .. '"/*.lua 2>/dev/null')
    if ls then
        for file in ls:lines() do dofile(file) end
        ls:close()
    end
end

-- ---------------------------------------------------------------------------
-- Plugins
-- ---------------------------------------------------------------------------
-- hy3 registers hl.plugin.hy3 only once it's loaded (by `hyprpm reload` below),
-- so resolve its dispatchers lazily, at keypress time.
local function hy3(name, ...)
    local args = table.pack(...)
    return function()
        local p = hl.plugin.hy3
        if not p then
            hl.notification.create({ text = "hy3 is not loaded", timeout = 3000 })
            return
        end
        local d = p[name](table.unpack(args, 1, args.n))
        if type(d) == "function" then d() else hl.dispatch(d) end
    end
end

hl.config({ general = { layout = "hy3" } })

-- hy3's options only exist once it's loaded; the config is reloaded after
-- `hyprpm reload` (see autostart), at which point this applies.
if hl.plugin.hy3 then
    hl.config({
        plugin = {
            hy3 = {
                node_collapse_policy = 2, -- remove a group once it only holds one window (i3-like)
                tabs = { height = 22 },
            },
        },
    })
end

-- ---------------------------------------------------------------------------
-- Environment / autostart
-- ---------------------------------------------------------------------------
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")

-- exec-once
hl.on("hyprland.start", function()
    hl.exec_cmd("hyprpm reload -n && hyprctl reload")
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP XDG_SESSION_TYPE XDG_SESSION_DESKTOP DESKTOP_SESSION")
    hl.exec_cmd("swaybg -i " .. dotfiles .. "/wallpaper")
    hl.exec_cmd("waybar -c ~/.config/waybar/config-hyprland.jsonc")
    hl.exec_cmd("hypridle")
end)

-- exec (every config load, so dunst picks up theme changes)
hl.exec_cmd("pkill dunst; dunst")

-- ---------------------------------------------------------------------------
-- Look & feel
-- ---------------------------------------------------------------------------
hl.config({
    general = {
        gaps_in     = 4,
        gaps_out    = 8,
        border_size = 0,
    },
    decoration = {
        rounding = 0,
    },
    animations = {
        enabled = false,
    },
    misc = {
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
    },
})

-- ---------------------------------------------------------------------------
-- Input
-- ---------------------------------------------------------------------------
hl.config({
    input = {
        repeat_delay = 250,
        repeat_rate  = 40,
    },
})

-- Don't idle while something is fullscreen (sway: inhibit_idle fullscreen)
hl.window_rule({
    name         = "idle-inhibit-fullscreen",
    match        = { class = ".*" },
    idle_inhibit = "fullscreen",
})

-- ---------------------------------------------------------------------------
-- Keybindings
-- ---------------------------------------------------------------------------
local function key(mods, k)
    if mods == "" then return k end
    return mods .. " + " .. k
end

-- Media keys (repeat while held, work on lock screen)
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("pactl set-sink-volume @DEFAULT_SINK@ +10%"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("pactl set-sink-volume @DEFAULT_SINK@ -10%"), { locked = true, repeating = true })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("pactl set-sink-mute @DEFAULT_SINK@ toggle"),  { locked = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl set +5%"),                      { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"),                      { locked = true, repeating = true })

-- Apps / launchers
hl.bind(key(M, "Return"),              hl.dsp.exec_cmd("ghostty"))
hl.bind("ALT + space",                 hl.dsp.exec_cmd("rofi -show drun"))
hl.bind(key(M .. " + ALT", "space"),   hl.dsp.exec_cmd("rofi -show window"))
hl.bind(key(M .. " + SHIFT", "B"),     hl.dsp.exec_cmd("rofi -show bluetooth-v2"))
hl.bind("CTRL + SHIFT + 4",            hl.dsp.exec_cmd('grim -g "$(slurp)" - | wl-copy'))

-- Lock / exit / reload
hl.bind(key(M .. " + ALT", "Delete"),  hl.dsp.exec_cmd("hyprlock"))
hl.bind(key(M .. " + SHIFT", "E"),     hl.dsp.exec_cmd("swaynag -t warning -m 'Do you really want to exit Hyprland? This will end your Wayland session.' -B 'Yes, exit Hyprland' \"hyprctl dispatch 'hl.dsp.exit()'\""))
hl.bind(key(M .. " + SHIFT", "C"),     hl.dsp.reload_config())

-- Window management
hl.bind(key(M .. " + SHIFT", "Q"),     hy3("kill_active"))
hl.bind(key(M, "F"),                   hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
hl.bind(key(M .. " + SHIFT", "space"), hl.dsp.window.float({ action = "toggle" }))
hl.bind(key(M, "A"),                   hy3("change_focus", "raise"))

local dirs = { H = "l", J = "d", K = "u", L = "r" }
for k, d in pairs(dirs) do
    hl.bind(key(M, k),                     hy3("move_focus", d))
    hl.bind(key(M .. " + SHIFT", k),       hy3("move_window", d))
    hl.bind(key(M .. " + SHIFT + ALT", k), hl.dsp.workspace.move({ monitor = d }))
end

-- Splits / layouts (i3 split h|v, layout tabbed|stacking|toggle split)
hl.bind(key(M .. " + CTRL", "H"), hy3("make_group", "h"))
hl.bind(key(M .. " + CTRL", "V"), hy3("make_group", "v"))
hl.bind(key(M, "W"),              hy3("change_group", "toggletab"))
hl.bind(key(M, "S"),              hy3("change_group", "toggletab")) -- hy3 has no stacking; tabs are closest
hl.bind(key(M, "E"),              hy3("change_group", "opposite"))

-- Mouse: mod+LMB drag to move, mod+RMB drag to resize
hl.bind(key(M, "mouse:272"), hl.dsp.window.drag(),   { mouse = true })
hl.bind(key(M, "mouse:273"), hl.dsp.window.resize(), { mouse = true })

-- Scratchpad -> special workspace
hl.bind(key(M .. " + SHIFT", "minus"), hl.dsp.window.move({ workspace = "special:scratchpad", follow = false }))
hl.bind(key(M, "minus"),               hl.dsp.workspace.toggle_special("scratchpad"))

-- Workspaces
hl.bind(key(M, "Tab"),             hl.dsp.focus({ workspace = "previous" }))
hl.bind(key(M .. " + SHIFT", "Tab"), hl.dsp.focus({ workspace = "m+1" }))

for i = 1, 10 do
    local k = tostring(i % 10) -- 10 maps to key 0
    hl.bind(key(M, k),             hl.dsp.focus({ workspace = i }))
    hl.bind(key(M .. " + SHIFT", k), hy3("move_to_workspace", tostring(i)))
end

-- Resize mode
hl.bind(key(M, "R"), hl.dsp.submap("resize"))
hl.define_submap("resize", function()
    local steps = {
        H = { -10, 0 }, J = { 0, 10 }, K = { 0, -10 }, L = { 10, 0 },
        Left = { -10, 0 }, Down = { 0, 10 }, Up = { 0, -10 }, Right = { 10, 0 },
    }
    for k, s in pairs(steps) do
        hl.bind(k, hl.dsp.window.resize({ x = s[1], y = s[2], relative = true }), { repeating = true })
    end
    hl.bind("Return",    hl.dsp.submap("reset"))
    hl.bind("Escape",    hl.dsp.submap("reset"))
    hl.bind(key(M, "R"), hl.dsp.submap("reset"))
end)
