hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
hl.monitor({ output = "eDP-1", mode = "preferred", position = "auto", scale = 1 })

-- Set programs that you use
local terminal = "kitty"
local fileManager = "dolphin"
local browser = "chromium"
local menu = "wofi -iIa --show drun --style ~/.config/wofi/style.css -W 800"

if require("environment").omarchy_kernel_option_enabled("omarchy.qemu_virgl=1") then
  hl.config({ cursor = { invisible = true } })
  hl.on("hyprland.start", function() hl.exec_cmd("/usr/local/bin/omarchy-native-display-sync") end)
  terminal = "foot"
end

local cursorTheme = "BreezeX-Black"
local cursorSize = "32"

local launch = function(cmd) return "uwsm-app -- " .. cmd end

-- Execute your favorite apps at launch
hl.on("hyprland.start", function()
  hl.exec_cmd(launch("quickshell"))
  hl.exec_cmd(launch("nwg-dock-hyprland -d -p bottom -i 56 -mb 3 -nolauncher"))
  hl.exec_cmd(launch("hypridle"))
  hl.exec_cmd("~/.config/hypr/scripts/plasma-wallpaper-dbus.py")
  hl.exec_cmd("~/.config/hypr/scripts/wallpaper.sh restore")
  hl.exec_cmd("hyprctl setcursor " .. cursorTheme .. " " .. cursorSize)
  hl.exec_cmd(launch("yin_yang --minimized"))
  hl.exec_cmd(launch("dolphin --daemon"))
  hl.exec_cmd(launch("dropbox"))
end)

hl.env("XCURSOR_THEME", cursorTheme)
hl.env("XCURSOR_SIZE", cursorSize)
hl.env("QT_QPA_PLATFORMTHEME", "kde")
hl.env("TERMINAL", terminal)

-- Expose ~/.local/bin (hyprscreenshot, screenrecord, lid-guard, launch-or-focus, ...) to spawned commands.
-- Hyprland's session PATH (from systemd/uwsm) does not include it. Dedupe so reloads don't grow it.
local localBin = ((os and os.getenv and os.getenv("HOME")) or "/home/colorfulfool") .. "/.local/bin"
local parts, seen = { localBin }, { [localBin] = true }
for dir in os.getenv("PATH"):gmatch("[^:]+") do
  if not seen[dir] then
    seen[dir] = true
    parts[#parts + 1] = dir
  end
end
hl.env("PATH", table.concat(parts, ":"))

hl.config({
  input = {
    kb_layout = "us",
    follow_mouse = 1,
    touchpad = {
      natural_scroll = true
    },
    natural_scroll = true,
    sensitivity = 0,
    repeat_delay = 200,
    repeat_rate = 30
  },
  cursor = {
    hide_on_key_press = true
  },
  general = {
    gaps_in = 5,
    gaps_out = 12,
    border_size = 2,
    col = {
      active_border = { colors = { "rgba(33ccffee)", "rgba(00ff99ee)" }, angle = 45 },
      inactive_border = "rgba(ffffff00)"
    },
    snap = {
      border_overlap = true
    },
    layout = "scrolling",
    allow_tearing = false
  },
  decoration = {
    rounding = 8,
    shadow = {
      enabled = true,
      range = 12,
      render_power = 2,
      color = "rgba(00000044)",
      color_inactive = "rgba(00000028)"
    },
    blur = {
      enabled = true,
      size = 3,
      passes = 1,
      vibrancy = 0.1696
    }
  },
  group = {
    col = {
      border_active = { colors = { "rgba(33ccffee)", "rgba(00ff99ee)" }, angle = 45 },
      border_inactive = "rgba(ffffff00)"
    },
    groupbar = {
      font_family = "JetBrainsMono Nerd Font",
      gradients = true,
      col = {
        active = "rgba(24242499)",
        inactive = "rgba(00000099)"
      },
      gaps_in = 0,
      gaps_out = 0
    }
  },
  animations = {
    enabled = true
  },
  dwindle = {
    preserve_split = true
  },
  scrolling = {
    fullscreen_on_one_column = false,
    wrap_swapcol = false
  },
  misc = {
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
    enable_anr_dialog = false
  },
  binds = {
    -- Let focus/scroll move off a fullscreen window instead of being stuck on it.
    movefocus_cycles_fullscreen = true,
    -- Treat app-requested fullscreen (video, F11) as layout-handled too, so it can be scrolled away.
    client_requested_fs_uses_layout_handler = true
  }
})

-- Natural scroll in vm
hl.device({ name = "qemu-virtio-tablet", natural_scroll = true })

hl.gesture({ fingers = 3, direction = "horizontal", action = "scroll_move" })
hl.gesture({ fingers = 3, direction = "vertical", action = "workspace" })

hl.animation({ leaf = "windows", enabled = true, speed = 7, bezier = "default" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 7, bezier = "default", style = "popin 80%" })
hl.animation({ leaf = "border", enabled = true, speed = 10, bezier = "default" })
hl.animation({ leaf = "borderangle", enabled = true, speed = 8, bezier = "default" })
hl.animation({ leaf = "fade", enabled = true, speed = 7, bezier = "default" })
hl.curve("layer-hold", { type = "bezier", points = { { 1.0, 0.0 }, { 1.0, 0.2 } } })
hl.animation({ leaf = "fadeLayers", enabled = true, speed = 3, bezier = "default" })
hl.animation({ leaf = "fadeLayersIn", enabled = false, speed = 3, bezier = "default" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 4, bezier = "layer-hold" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 6, bezier = "default", style = "slidevert" })

hl.window_rule({ match = { tag = "floating-window" }, float = true, center = true, size = "800 600" })
hl.window_rule({
  match = { class = "blueberry.py|Impala|Wiremix|org.gnome.NautilusPreviewer|com.gabm.satty|Omarchy|About|TUI.float|Netsoft-com.netsoft.hubstaff" },
  tag = "floating-window"
})
hl.window_rule({
  match = { class = "xdg-desktop-portal-gtk|DesktopEditors|org.gnome.Nautilus", title = "^(Open.*Files?|Open [F|f]older.*|Save.*Files?|Save.*As|Save|All Files)" },
  tag = "floating-window"
})
hl.window_rule({ match = { title = "Picture in picture" }, border_size = 0, rounding = 15 })
hl.window_rule({ match = { class = "^Godot$", title = "^Godot$" }, tile = true })
hl.window_rule({ match = { class = "^blender$", title = "^Blender$" }, size = "900 600", center = true })
hl.window_rule({
  match = { class = "better_control.py" },
  float = true,
  border_size = 0,
  animation = "slide top",
  move = "(monitor_w/2-400) (60)",
  size = "800 550",
  rounding = 10,
  opacity = "0.95"
})
-- The OS keyring/Wi-Fi password prompt is plasma-nm's NetworkManager secret
-- agent, running inside kded6 (D-Bus org.kde.plasmanetworkmanagement), so its
-- window class is the kded6 desktop-file name. Float it instead of tiling.
hl.window_rule({ match = { class = "^(org\\.kde\\.)?kded6$" }, float = true, center = true })
hl.window_rule({ match = { class = "^org\\.gnome\\.Calculator$" }, float = true, center = true })
hl.window_rule({ match = { class = ".*" }, suppress_event = "maximize" })

hl.layer_rule({ match = { namespace = "wofi" }, animation = "fade" })
hl.layer_rule({ match = { namespace = "wofi" }, blur = true })
hl.layer_rule({ match = { namespace = "quickshell" }, blur = true })
hl.layer_rule({ match = { namespace = "nwg-dock" }, animation = "slide bottom", blur = true, ignore_alpha = 0.55 })
hl.layer_rule({ match = { namespace = "wallpaper" }, no_anim = true, animation = "none" })

hl.bind("SUPER + X", hl.dsp.window.close())
hl.bind("SUPER + C", hl.dsp.window.close())
hl.bind("SUPER + W", hl.dsp.window.close())
hl.bind("SUPER + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind("SUPER + P", hl.dsp.exec_cmd("hyprpicker --autocopy"))
hl.bind("SUPER + SHIFT + P", hl.dsp.window.pseudo())
hl.bind("SUPER + F", hl.dsp.window.fullscreen({ layout_aware = true }))
hl.bind("SUPER + SHIFT + G", hl.dsp.group.toggle())
hl.bind("SUPER + G", hl.dsp.layout("togglesplit"))
hl.bind("SUPER + ALT + G", hl.dsp.group.next())
-- Toggle dock visibility. Pattern must not be anchored: uwsm-app execs the
-- full path (/bin/nwg-dock-hyprland). [n] keeps pkill from matching its own
-- sh -c wrapper, whose command line also contains the dock name.
hl.bind("SUPER + ALT + D", hl.dsp.exec_cmd("pkill -RTMIN+1 -f '[n]wg-dock-hyprland'"), { description = "Toggle dock" })

hl.bind("SUPER + Return", hl.dsp.exec_cmd(launch(terminal)))
hl.bind("SUPER + R", hl.dsp.exec_cmd(menu))
hl.bind("SUPER + E", hl.dsp.exec_cmd(launch(fileManager)))
hl.bind("SUPER + B", hl.dsp.exec_cmd(launch(browser)), { description = "Browser" })
hl.bind("SUPER + SHIFT + B", hl.dsp.exec_cmd(launch(browser .. " --private")), { description = "Browser (private)" })
hl.bind("SUPER + CTRL + L", hl.dsp.exec_cmd("pidof hyprlock || hyprlock"), { description = "Lock screen" })
hl.bind("SUPER + SHIFT + L", hl.dsp.exec_cmd("lid-guard mode toggle"), { description = "Cycle sleep mode (allow / awake / agents)" })
hl.bind("SUPER + M", hl.dsp.exec_cmd("launch-or-focus lollypop flatpak run org.gnome.Lollypop"), { description = "Music" })
hl.bind("SUPER + T", hl.dsp.exec_cmd(launch(terminal .. " -e btop")), { description = "Top" })
hl.bind("SUPER + ALT + W", hl.dsp.exec_cmd("~/.config/hypr/scripts/wallpaper.sh cycle"), { description = "Cycle wallpaper" })
hl.bind("SUPER + H", hl.dsp.exec_cmd("~/.config/hypr/scripts/hubstaff-toggle.sh"), { description = "Hubstaff toggle timer" })

hl.bind("Print", hl.dsp.exec_cmd("hyprscreenshot"))
hl.bind("ALT + SHIFT + 3", hl.dsp.exec_cmd("hyprscreenshot -m eDP-1"))
hl.bind("ALT + SHIFT + 4", hl.dsp.exec_cmd("hyprscreenshot"))
hl.bind("SUPER + SHIFT + R", hl.dsp.exec_cmd("screenrecord"), { description = "Screen record fullscreen (toggle to stop)" })

hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("pamixer -u; pamixer -i 5; date +%s%N > $HOME/.cache/quickshell-audio-poke"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("pamixer -u; pamixer -d 5; date +%s%N > $HOME/.cache/quickshell-audio-poke"), { locked = true, repeating = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("pamixer --default-source -m"), { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("pamixer -t; date +%s%N > $HOME/.cache/quickshell-audio-poke"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl set 10%+"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 10%-"), { locked = true, repeating = true })

hl.bind("SUPER + left", hl.dsp.focus({ direction = "left" }))
hl.bind("SUPER + right", hl.dsp.focus({ direction = "right" }))
hl.bind("SUPER + up", hl.dsp.focus({ direction = "up" }))
hl.bind("SUPER + down", hl.dsp.focus({ direction = "down" }))

hl.bind("SUPER + SHIFT + left", hl.dsp.window.move({ direction = "left" }))
hl.bind("SUPER + SHIFT + right", hl.dsp.window.move({ direction = "right" }))
hl.bind("SUPER + SHIFT + up", hl.dsp.window.move({ direction = "up" }))
hl.bind("SUPER + SHIFT + down", hl.dsp.window.move({ direction = "down" }))

hl.bind("SUPER + ALT + right", hl.dsp.window.resize({ x = 100, y = 0, relative = true }))
hl.bind("SUPER + ALT + left", hl.dsp.window.resize({ x = -100, y = 0, relative = true }))
hl.bind("SUPER + ALT + up", hl.dsp.window.resize({ x = 0, y = -100, relative = true }))
hl.bind("SUPER + ALT + down", hl.dsp.window.resize({ x = 0, y = 100, relative = true }))

hl.bind("SUPER + code:35", hl.dsp.focus({ direction = "left" }))
hl.bind("SUPER + code:38", hl.dsp.focus({ direction = "right" }))
hl.bind("SUPER + code:37", hl.dsp.focus({ direction = "up" }))
hl.bind("SUPER + code:36", hl.dsp.focus({ direction = "down" }))

hl.bind("SUPER + SHIFT + code:35", hl.dsp.window.move({ direction = "left" }))
hl.bind("SUPER + SHIFT + code:38", hl.dsp.window.move({ direction = "right" }))
hl.bind("SUPER + SHIFT + code:37", hl.dsp.window.move({ direction = "up" }))
hl.bind("SUPER + SHIFT + code:36", hl.dsp.window.move({ direction = "down" }))

hl.bind("SUPER + ALT + code:35", hl.dsp.window.resize({ x = 100, y = 0, relative = true }))
hl.bind("SUPER + ALT + code:38", hl.dsp.window.resize({ x = -100, y = 0, relative = true }))
hl.bind("SUPER + ALT + code:37", hl.dsp.window.resize({ x = 0, y = -100, relative = true }))
hl.bind("SUPER + ALT + code:36", hl.dsp.window.resize({ x = 0, y = 100, relative = true }))

for i = 1, 4 do
  local key = i % 10
  hl.bind("SUPER + " .. key, hl.dsp.focus({ workspace = i }))
  hl.bind("SUPER + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

hl.bind("SUPER + S", hl.dsp.workspace.toggle_special("magic"))
hl.bind("SUPER + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }))

hl.bind("SUPER + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind("SUPER + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })

hl.bind("SUPER + period", hl.dsp.layout("move +col"))
hl.bind("SUPER + comma", hl.dsp.layout("move -col"))

hl.bind("SUPER + SHIFT + comma", hl.dsp.layout("swapcol l"))
hl.bind("SUPER + SHIFT + period", hl.dsp.layout("swapcol r"))

hl.bind("SUPER + equal", hl.dsp.layout("colresize +conf"))
hl.bind("SUPER + minus", hl.dsp.layout("colresize -conf"))
