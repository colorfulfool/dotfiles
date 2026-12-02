#!/bin/bash
set -u

state="$HOME/.local/state/omarchy/settings/weather.json"
lat=""
lon=""

if [[ -s $state ]]; then
  lat=$(jq -r '(.latitude // empty) | tostring' "$state" 2>/dev/null || true)
  lon=$(jq -r '(.longitude // empty) | tostring' "$state" 2>/dev/null || true)
fi

if [[ -z $lat || -z $lon || $lat == "null" || $lon == "null" ]]; then
  coords=$(curl -fsS --max-time 8 "https://wttr.in/?format=j1" 2>/dev/null | jq -r '.nearest_area[0] | "\(.latitude) \(.longitude)"' 2>/dev/null) || exit 1
  lat=${coords%% *}
  lon=${coords##* }
fi

[[ -n $lat && -n $lon && $lat != "null" && $lon != "null" ]] || exit 1

forecast=$(curl -fsS --max-time 8 "https://api.open-meteo.com/v1/forecast?latitude=${lat}&longitude=${lon}&current=temperature_2m,apparent_temperature,weather_code,is_day&timezone=auto" 2>/dev/null) || exit 1

aqi=""
iqair=$(timeout 45 chromium --headless=new --disable-gpu --no-sandbox "https://www.iqair.com/air-quality/kazakhstan/almaty-oblysy/almaty/audit-commission-for-the-city-of-almaty" --dump-dom 2>/dev/null || true)
if [[ -n $iqair ]]; then
  aqi=$(printf '%s' "$iqair" | sed 's/<[^>]*>//g' | grep -oE '[0-9]+US AQI' | head -n1 | grep -oE '^[0-9]+' || true)
fi
[[ $aqi =~ ^[0-9]+$ ]] || aqi=""

[[ $aqi =~ ^[0-9]+$ ]] || aqi=null

cache="${1:-${XDG_CACHE_HOME:-$HOME/.cache}/quickshell/weather.json}"

out=$(jq -cn --argjson f "$forecast" --argjson aqi "$aqi" \
  '{temperature: ($f.current.temperature_2m // null), apparent: ($f.current.apparent_temperature // null), aqi: $aqi, weather: ($f.current.weather_code // null), day: ($f.current.is_day // null)}') || exit 1

# Persist the last good read so a reload can show it while revalidating.
# If this run failed to scrape AQI, keep the previous cached value.
cache_out=$out
if [[ $aqi == null && -s $cache ]]; then
  prev_aqi=$(jq -r '.aqi // empty' "$cache" 2>/dev/null || true)
  if [[ $prev_aqi =~ ^[0-9]+$ ]]; then
    cache_out=$(jq -cn --argjson o "$out" --argjson aqi "$prev_aqi" '$o | .aqi = $aqi')
  fi
fi

if [[ -n $cache_out ]]; then
  mkdir -p "$(dirname "$cache")" 2>/dev/null || true
  if tmp=$(mktemp "$cache.XXXXXX" 2>/dev/null); then
    printf '%s\n' "$cache_out" >"$tmp" && mv -f "$tmp" "$cache" || rm -f "$tmp"
  fi
fi

printf '%s\n' "$out"
