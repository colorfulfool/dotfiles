#!/usr/bin/env bash
# Random wallpaper fetcher for swaybg (ARM-safe, no hyprpaper/omarchy bar).
# Usage:
#   wallpaper.sh next     # download random wallpaper, apply via swaybg
#   wallpaper.sh cycle    # cycle to the next local wallpaper in $WALL_DIR
#   wallpaper.sh set PATH # apply an existing image (Dolphin "Set as Wallpaper")
#   wallpaper.sh restore  # re-apply remembered wallpaper (autostart)
#
# Downloads random images from Wallhaven (SFW + sketchy, 16:9, >= 2560x1440 by default).
# Override with env vars: WALLHAVEN_QUERY, WALLHAVEN_API_KEY, WALLHAVEN_PURITY,
# WALLHAVEN_CATEGORIES, WALLHAVEN_ATLEAST, WALLHAVEN_RATIOS.
#
# Downloads -> $HOME/Pictures/wallpapers/
# State     -> $HOME/.local/state/swaybg/current-wallpaper (and hyprpaper compat)
set -euo pipefail

WALL_DIR="${WALL_DIR:-$HOME/Pictures/wallpapers}"
STATE_DIR="$HOME/.local/state/swaybg"
STATE_FILE="$STATE_DIR/current-wallpaper"
# keep hyprpaper state in sync for compat if user switches back
HYPR_STATE_DIR="$HOME/.local/state/hyprpaper"
HYPR_STATE_FILE="$HYPR_STATE_DIR/current-wallpaper"
FALLBACK="$HOME/.dotfiles/nix/city.jpg"
MAX_KEEP=50

# Wallhaven search settings (override via environment).
# purity: bitmask - 100 = SFW, 010 = sketchy, 001 = NSFW (110 = SFW + sketchy)
# categories: bitmask of 100 (general) + 010 (anime) + 001 (people)
WALLHAVEN_API="${WALLHAVEN_API:-https://wallhaven.cc/api/v1/search}"
WALLHAVEN_QUERY="${WALLHAVEN_QUERY:-}"
WALLHAVEN_API_KEY="${WALLHAVEN_API_KEY:-}"
WALLHAVEN_PURITY="${WALLHAVEN_PURITY:-111}"
WALLHAVEN_CATEGORIES="${WALLHAVEN_CATEGORIES:-111}"
WALLHAVEN_ATLEAST="${WALLHAVEN_ATLEAST:-2560x1440}"
WALLHAVEN_RATIOS="${WALLHAVEN_RATIOS:-16x9}"

notify() {
  if command -v notify-send >/dev/null 2>&1; then
    timeout 2 notify-send "Wallpaper" "$1" >/dev/null 2>&1 || true
  else
    echo "wallpaper: $1"
  fi
}

apply_wallpaper() {
  local img="$1"
  if [[ ! -f $img ]]; then
    echo "wallpaper: not found: $img" >&2
    return 1
  fi
  if ! command -v swaybg >/dev/null 2>&1; then
    echo "wallpaper: swaybg not installed (pacman -S swaybg)" >&2
    return 1
  fi
  # Start the new instance BEFORE stopping the old one so the screen never
  # shows an unpainted (black) background in between. swaybg has no
  # crossfade support (and swww, which does fades, isn't packaged for Arch
  # ARM), so the switch is a hard cut — but with no black flash.
  # Remember PIDs first so we only kill the instance(s) we replace.
  local -a olds=()
  mapfile -t olds < <(pgrep -x swaybg 2>/dev/null || true)
  swaybg -i "$img" -m fill >/dev/null 2>&1 &
  sleep 0.5 # let the new layer-shell surface paint a frame first
  if ((${#olds[@]})); then
    kill "${olds[@]}" 2>/dev/null || true
  fi
  # Remember for restore
  mkdir -p "$STATE_DIR" "$HYPR_STATE_DIR"
  printf '%s\n' "$img" >"$STATE_FILE"
  printf '%s\n' "$img" >"$HYPR_STATE_FILE"
}

cmd_next() {
  mkdir -p "$WALL_DIR"
  if ! command -v jq >/dev/null 2>&1; then
    notify "jq not installed (pacman -S jq)"
    return 1
  fi

  local tmpjson tmp
  tmpjson="$(mktemp --suffix=.json)"
  tmp="$(mktemp --suffix=.jpg)"
  # shellcheck disable=SC2064
  trap "rm -f '$tmpjson' '$tmp'" EXIT

  local -a args=(
    -sSL --max-time 30 --retry 2 --get
    --data-urlencode "sorting=random"
    --data-urlencode "categories=$WALLHAVEN_CATEGORIES"
    --data-urlencode "purity=$WALLHAVEN_PURITY"
    --data-urlencode "atleast=$WALLHAVEN_ATLEAST"
    --data-urlencode "ratios=$WALLHAVEN_RATIOS"
  )
  [[ -n $WALLHAVEN_QUERY ]] && args+=(--data-urlencode "q=$WALLHAVEN_QUERY")
  [[ -n $WALLHAVEN_API_KEY ]] && args+=(--data-urlencode "apikey=$WALLHAVEN_API_KEY")

  if ! curl "${args[@]}" "$WALLHAVEN_API" -o "$tmpjson"; then
    notify "Wallhaven request failed (offline?) — keeping current wallpaper"
    return 1
  fi

  local url
  url="$(jq -r '.data[]?.path // empty' "$tmpjson" 2>/dev/null | shuf -n 1 || true)"
  if [[ -z $url ]]; then
    notify "No Wallhaven results — keeping current wallpaper"
    return 1
  fi

  local ext="${url##*.}"
  case "$ext" in
    jpg | jpeg | png | webp) ;;
    *) ext=jpg ;;
  esac

  if ! curl -sSL --max-time 60 --retry 2 "$url" -o "$tmp"; then
    notify "Download failed (offline?) — keeping current wallpaper"
    return 1
  fi
  if ! file --mime-type "$tmp" | grep -q 'image/'; then
    notify "Download failed (bad response) — keeping current wallpaper"
    return 1
  fi

  local dest="$WALL_DIR/wallpaper-$(date +%Y%m%d-%H%M%S).$ext"
  mv "$tmp" "$dest"
  trap - EXIT
  rm -f "$tmpjson"
  ls -1t "$WALL_DIR"/wallpaper-* 2>/dev/null | tail -n +$((MAX_KEEP + 1)) | xargs -r rm -f --
  apply_wallpaper "$dest"
  notify "New wallpaper: $(basename "$dest")"
}

cmd_cycle() {
  if [[ ! -d $WALL_DIR ]]; then
    notify "No wallpaper folder: $WALL_DIR"
    return 1
  fi

  local -a files=()
  mapfile -d '' -t files < <(
    find "$WALL_DIR" -maxdepth 1 -type f \
      \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \
      -o -iname '*.bmp' -o -iname '*.gif' -o -iname '*.avif' \) -print0 |
      sort -z
  )

  local count="${#files[@]}"
  if ((count == 0)); then
    notify "No wallpapers in $WALL_DIR"
    return 1
  fi

  # Find where we are in the list, then advance (wrapping around).
  local current="" i next=0
  [[ -f $STATE_FILE ]] && current="$(cat "$STATE_FILE")"
  for i in "${!files[@]}"; do
    if [[ ${files[$i]} == "$current" ]]; then
      next=$(((i + 1) % count))
      break
    fi
  done

  apply_wallpaper "${files[$next]}"
  notify "$((next + 1))/$count $(basename "${files[$next]}")"
}

cmd_set() {
  local img="${1:-}"
  if [[ -z $img ]]; then
    echo "Usage: $(basename "$0") set PATH" >&2
    return 1
  fi
  if [[ ! -f $img ]]; then
    notify "Not found: $img"
    return 1
  fi
  apply_wallpaper "$img"
  notify "New wallpaper: $(basename "$img")"
}

cmd_restore() {
  # 1. swaybg state
  if [[ -f $STATE_FILE ]]; then
    local saved; saved="$(cat "$STATE_FILE")"
    if [[ -f $saved ]]; then
      apply_wallpaper "$saved"
      return 0
    fi
  fi
  # 2. hyprpaper compat state
  if [[ -f $HYPR_STATE_FILE ]]; then
    local saved; saved="$(cat "$HYPR_STATE_FILE")"
    if [[ -f $saved ]]; then
      apply_wallpaper "$saved"
      return 0
    fi
  fi
  # 3. newest download
  local latest
  latest="$(ls -1t "$WALL_DIR"/wallpaper-*.jpg 2>/dev/null | head -n 1 || true)"
  if [[ -n ${latest:-} && -f $latest ]]; then
    apply_wallpaper "$latest"
    return 0
  fi
  # 4. fallback
  if [[ -f $FALLBACK ]]; then
    apply_wallpaper "$FALLBACK"
    return 0
  fi
  echo "wallpaper: no wallpaper to restore (no state, no downloads, no fallback)" >&2
  return 1
}

case "${1:-}" in
  next) cmd_next ;;
  cycle) cmd_cycle ;;
  set) cmd_set "${2:-}" ;;
  restore) cmd_restore ;;
  *) echo "Usage: $(basename "$0") {next|cycle|set PATH|restore}" >&2; exit 1 ;;
esac
