#!/bin/bash
set -e

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Arch Linux dependencies for dotfiles

packages=(
  # Hyprland desktop
  hyprland
  wofi
  quickshell # bar (started by hyprland.lua)
  swaybg
  hypridle
  hyprlock
  uwsm

  # Terminal
  kitty

  # Shell & prompt
  zsh
  starship
  fzf
  bat
  zoxide
  stow

  # Dev tools
  neovim
  git
  github-cli
  jq

  # LSP servers
  lua-language-server
  tailwindcss-language-server

  # Audio/media/brightness
  pamixer
  playerctl
  brightnessctl
  pipewire-pulse
  gammastep

  # better-control runtime deps (fork installed via `make install` below)
  gtk3
  bluez
  bluez-utils
  python-gobject
  python-dbus
  python-psutil
  python-evdev
  python-qrcode
  python-setproctitle
  python-pydbus
  python-requests
  python-pillow
  power-profiles-daemon
  make

  # System monitor
  btop

  # Multimedia
  mpv
  imv
  yt-dlp
  ani-cli
  calibre

  # File management
  dolphin # SUPER+E, FileManager1 D-Bus service, Dolphin "Set as Wallpaper"
  kio-admin # Dolphin "Open as Administrator" (admin:/); KF6 KIO has no built-in sudo prompt
  xdg-utils
  xdg-desktop-portal
  xdg-desktop-portal-gtk
  xdg-desktop-portal-hyprland # screen sharing / portal backend for Hyprland

  # Wayland clipboard
  wl-clipboard
  wl-clip-persist

  # Screen recording (Super+Shift+R)
  gpu-screen-recorder

  # Image/video tools
  imagemagick
  ffmpeg
  curl
  libnotify

  # Fonts
  ttf-jetbrains-mono-nerd

  # Qt/KDE theming
  qt6ct

  # GTK/GNOME integration
  glib2

  # Bluetooth/Network
  blueman
  networkmanager
  plasma-nm # kded6 NetworkManager secret agent (Wi-Fi password prompt)
  tailscale # quickshell tailnet switcher

  # Input method (CapsLock compose via ~/.XCompose)
  fcitx5

  # AUR/third-party
  yin-yang
  breezex-cursor-theme # BreezeX-Black (hyprland.lua, kcminputrc)
  hyprscreenshot-git   # Print / Alt+Shift+3 / Alt+Shift+4 (replaces hyprshot)
  herdr-bin            # lid-guard + herdr-server.service

  # Optional apps
  chromium
  zathura
)

# Not available on ARM/aarch64 — kept last so they can't break the install above
x86_only=(
  mise
)

if command -v yay &>/dev/null; then
  aur_helper=yay
elif command -v paru &>/dev/null; then
  aur_helper=paru
else
  echo "No AUR helper found. Install yay or paru first."
  exit 1
fi

sudo pacman -Syy

$aur_helper -S --needed --noconfirm "${packages[@]}"

for p in "${x86_only[@]}"; do
  $aur_helper -S --needed --noconfirm "$p" || echo "warning: skipping $p (not available on this architecture)"
done

# European (en_GB) date/time formats. The session reads them from
# ~/.config/environment.d/10-locale.conf; glibc must have the locale
# generated or date/time silently fall back to en_US.
if ! locale -a | grep -qiE '^en_GB\.utf-?8$'; then
  if grep -qE '^#\s*en_GB\.UTF-8 UTF-8' /etc/locale.gen; then
    sudo sed -i -E 's/^#\s*en_GB\.UTF-8 UTF-8/en_GB.UTF-8 UTF-8/' /etc/locale.gen
  elif ! grep -qE '^en_GB\.UTF-8 UTF-8' /etc/locale.gen; then
    echo 'en_GB.UTF-8 UTF-8' | sudo tee -a /etc/locale.gen >/dev/null
  fi
  sudo locale-gen
fi

# GTK keeps its 24-hour clock setting separately from the locale.
gsettings set org.gnome.desktop.interface clock-format '24h' 2>/dev/null || true

# Expose the hypr helper scripts as commands, so keybinds (and anything else)
# can call them by name instead of hardcoding ~/.config/hypr/scripts/<x>.sh.
# ~/.local/bin is on PATH via ~/.config/environment.d/10-path.conf (stowed with
# the systemd package) and the interactive shell rc.
mkdir -p "$HOME/.local/bin"
for s in launch-or-focus screenrecord; do
  ln -sf "$script_dir/hypr/.config/hypr/scripts/$s.sh" "$HOME/.local/bin/$s"
done

# better-control: install my fork branch (upstream plus local fixes) instead
# of the AUR package.
BETTER_CONTROL_REPO="https://github.com/colorfulfool/better-control.git"
BETTER_CONTROL_BRANCH="ui-and-logging-fixes"

# `make install` writes to the same paths as the AUR package, so remove
# any AUR-installed version first to avoid file conflicts.
for p in better-control-git better-control; do
  if pacman -Qq "$p" &>/dev/null; then
    $aur_helper -Rns --noconfirm "$p"
  fi
done

tmp_dir=$(mktemp -d)
trap 'rm -rf "$tmp_dir"' EXIT
git clone --depth 1 --branch "$BETTER_CONTROL_BRANCH" "$BETTER_CONTROL_REPO" "$tmp_dir/better-control"
sudo make -C "$tmp_dir/better-control" install

# The bar's modules call toggle-better-control by name, but quickshell's PATH
# has no ~/.scripts or ~/.local/bin, so link it into /usr/local/bin. A link,
# not a copy: a stale copy there silently shadowed later fixes once.
if [ -x "$HOME/.scripts/toggle-better-control" ]; then
  sudo ln -sf "$HOME/.scripts/toggle-better-control" /usr/local/bin/toggle-better-control
else
  echo "warning: ~/.scripts/toggle-better-control missing; bar clicks won't open better-control" >&2
fi

# `plymouth quit --retain-splash` leaves the boot splash (the Arch logo) in the
# framebuffer. The greeter covers it, but when the greeter's compositor exits
# and the user session's VT is not drawn yet, that stale frame flashes back.
# Drop the override so plymouth hides the splash on quit.
sudo rm -f /etc/systemd/system/plymouth-quit.service.d/retain-splash.conf
sudo systemctl daemon-reload

# Custom UKI boot splash matching the minimal Plymouth theme (the Arch "A"
# centered on black). Keep it out of /usr/share/systemd/bootctl: systemd owns
# splash-arch.bmp and overwrites it with the full Arch Linux wordmark on
# upgrade. The mkinitcpio presets point at this stable path instead.
sudo install -Dm644 \
  "$script_dir/system/usr/local/share/plymouth/splash-arch.bmp" \
  /usr/local/share/plymouth/splash-arch.bmp
sudo install -Dm644 \
  "$script_dir/system/etc/mkinitcpio.d/linux.preset" \
  /etc/mkinitcpio.d/linux.preset
sudo install -Dm644 \
  "$script_dir/system/etc/mkinitcpio.d/linux-zen.preset" \
  /etc/mkinitcpio.d/linux-zen.preset
sudo mkinitcpio -P

# SDDM starts the Wayland greeter as its own Hyprland compositor. Keep its
# monitor scale in sync with the user session; scale="auto" picks 1.5 on the
# 14" 1080p internal panel (PPI ~144), making the greeter oversized.
sudo install -Dm644 \
  "$script_dir/system/usr/share/sddm/hyprland.lua" \
  /usr/share/sddm/hyprland.lua

# I2C-HID touchpad (MSFT0001:01 on the IdeaPad 3) stays bound but dead after
# hibernation. Reset it on resume; systemd only looks in /usr/lib, not /etc.
sudo install -Dm755 \
  "$script_dir/system/usr/lib/systemd/system-sleep/i2c-hid-touchpad-reset" \
  /usr/lib/systemd/system-sleep/i2c-hid-touchpad-reset

# OpenVPN's tun0 routes survive suspend while the VPN server host route does
# not, leaving QOpenVPN "connected" but blackholing all traffic. Restart the
# tunnel around sleep.
sudo install -Dm755 \
  "$script_dir/system/usr/lib/systemd/system-sleep/openvpn-restart-on-resume" \
  /usr/lib/systemd/system-sleep/openvpn-restart-on-resume

# Drop SSDP and Dropbox P2P broadcasts onto Docker bridges. Otherwise they
# count as traffic for traefik-lazyload and idle dev containers never stop.
sudo install -Dm644 \
  "$script_dir/system/etc/nftables.d/ssdp-docker-block.nft" \
  /etc/nftables.d/ssdp-docker-block.nft
sudo install -Dm644 \
  "$script_dir/system/etc/systemd/system/ssdp-docker-block.service" \
  /etc/systemd/system/ssdp-docker-block.service
sudo systemctl daemon-reload
sudo systemctl enable --now ssdp-docker-block.service

# Keep the data HDD quiet: arm the idle spindown when the disk is added. The
# rule must be one line, otherwise the RUN+= matches every uevent and hdparm
# starts poking the disk whenever an unrelated device (e.g. the BT mouse)
# reconnects.
sudo install -Dm644 \
  "$script_dir/system/etc/udev/rules.d/69-hdd-spindown.rules" \
  /etc/udev/rules.d/69-hdd-spindown.rules

# Docker's bridge FDB forgets idle MACs after 5 minutes. The next frame to any
# container is then flooded to every port on the bridge, which resets the idle
# timer of every lazyloaded container on it. Keep dynamic entries for 24h.
# The udev rule covers bridges created later (e.g. after a Docker restart).
sudo install -Dm644 \
  "$script_dir/system/etc/udev/rules.d/90-docker-bridge-ageing.rules" \
  /etc/udev/rules.d/90-docker-bridge-ageing.rules

# horizontal-wheel.py re-emits mouse events through /dev/uinput, which is
# root-only by default. Without this rule the service grabs the mouse, fails to
# open uinput, and loops, swallowing input so the mouse "barely works".
sudo install -Dm644 \
  "$script_dir/system/etc/udev/rules.d/60-uinput.rules" \
  /etc/udev/rules.d/60-uinput.rules
sudo udevadm control --reload
sudo udevadm trigger --name-match=uinput
for bridge in /sys/class/net/br-* /sys/class/net/docker0; do
  [ -e "$bridge" ] || continue
  sudo ip link set dev "${bridge##*/}" type bridge ageing_time 8640000
done
