-- Orionix — Hyprland configuration for plain Arch installs.
-- On Omarchy systems Orionix uses Omarchy's Hyprland setup and does not
-- install this file. Colors come from ~/.config/hypr/orionix-colors.lua,
-- which orionix-theme regenerates on every light/dark switch.

local home = os.getenv("HOME")
local c = dofile(home .. "/.config/hypr/orionix-colors.lua")

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("GDK_BACKEND", "wayland,x11,*")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "wayland")

hl.on("hyprland.start", function()
  hl.exec_cmd("dbus-update-activation-environment --systemd --all")
  hl.exec_cmd(home .. "/.local/bin/orionix-session")
end)

hl.config({
  general = {
    gaps_in = 4,
    gaps_out = 8,
    border_size = 2,
    col = {
      active_border = c.active_border,
      inactive_border = c.inactive_border,
    },
    resize_on_border = true,
    layout = "dwindle",
  },
  decoration = {
    rounding = 10,
    rounding_power = 3,
    active_opacity = 1.0,
    inactive_opacity = 0.97,
    shadow = {
      enabled = true,
      range = 20,
      render_power = 3,
      color = c.shadow,
    },
    blur = {
      enabled = true,
      size = 5,
      passes = 2,
      new_optimizations = true,
    },
  },
  animations = {
    enabled = true,
  },
  input = {
    kb_layout = "us",
    follow_mouse = 1,
    repeat_rate = 40,
    repeat_delay = 300,
    touchpad = {
      natural_scroll = true,
    },
  },
  dwindle = {
    preserve_split = true,
  },
  misc = {
    force_default_wallpaper = 0,
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
  },
})

-- Short, calm motion: one ease-out curve for everything.
hl.curve("orionixOut", { type = "bezier", points = { { 0.2, 0 }, { 0, 1 } } })
hl.animation({ leaf = "windows", enabled = true, speed = 5, bezier = "orionixOut" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 4, bezier = "orionixOut", style = "popin 92%" })
hl.animation({ leaf = "fade", enabled = true, speed = 4, bezier = "orionixOut" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = "orionixOut" })
hl.animation({ leaf = "layers", enabled = true, speed = 4, bezier = "orionixOut" })
hl.animation({ leaf = "border", enabled = true, speed = 8, bezier = "orionixOut" })

hl.layer_rule({ name = "orionix-dock", match = { namespace = "^orionix-dock$" }, blur = true, ignore_alpha = 0.35 })
hl.layer_rule({ name = "orionix-launcher", match = { namespace = "^orionix-launcher$" }, blur = true, ignore_alpha = 0.35 })
hl.layer_rule({ name = "orionix-keybinds", match = { namespace = "^orionix-keybinds$" }, blur = true, ignore_alpha = 0.35 })

-- ── keybindings ─────────────────────────────────────────────────────────────
local mod = "SUPER"

hl.bind(mod .. " + RETURN", hl.dsp.exec_cmd("foot"))
hl.bind(mod .. " + SPACE", hl.dsp.exec_cmd(home .. "/.local/bin/orionix-launcher"))
hl.bind(mod .. " + K", hl.dsp.exec_cmd(home .. "/.local/bin/orionix-keybinds"))
hl.bind(mod .. " + E", hl.dsp.exec_cmd("nautilus --new-window"))
hl.bind(mod .. " + B", hl.dsp.exec_cmd("zen-browser"))
hl.bind(mod .. " + Q", hl.dsp.window.close())
hl.bind(mod .. " + SHIFT + Q", hl.dsp.exit())
hl.bind(mod .. " + F", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
hl.bind(mod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + L", hl.dsp.exec_cmd("pidof hyprlock || hyprlock"))
hl.bind(mod .. " + SHIFT + R", hl.dsp.exec_cmd(home .. "/.local/bin/orionix-theme toggle"))
hl.bind(mod .. " + P", hl.dsp.exec_cmd([[grim -g "$(slurp)" - | wl-copy]]))

hl.bind(mod .. " + left", hl.dsp.focus({ direction = "l" }))
hl.bind(mod .. " + right", hl.dsp.focus({ direction = "r" }))
hl.bind(mod .. " + up", hl.dsp.focus({ direction = "u" }))
hl.bind(mod .. " + down", hl.dsp.focus({ direction = "d" }))
hl.bind(mod .. " + SHIFT + left", hl.dsp.window.swap({ direction = "l" }))
hl.bind(mod .. " + SHIFT + right", hl.dsp.window.swap({ direction = "r" }))
hl.bind(mod .. " + SHIFT + up", hl.dsp.window.swap({ direction = "u" }))
hl.bind(mod .. " + SHIFT + down", hl.dsp.window.swap({ direction = "d" }))

for i = 1, 9 do
  hl.bind(mod .. " + " .. i, hl.dsp.focus({ workspace = i }))
  hl.bind(mod .. " + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }))
end

hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Media and brightness keys
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl set 5%+"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"), { locked = true, repeating = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })
