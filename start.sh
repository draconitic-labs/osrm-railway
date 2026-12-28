#!/bin/bash
# Prepares the map on the volume, serves it, and refreshes it in the background.
set -u
MAP=${MAP:-Cambridge}
PROFILE=${PROFILE:-car}
REFRESH_DAYS=${REFRESH_DAYS:-30}
THREADS=${THREADS:-4}  # OSRM would use every core of the host, whatever the container may use
DATA=${DATA_DIR:-/data}
export API_KEY=${API_KEY:-} PORT=${PORT:-8080}

stop() { echo "$1" >&2; exit 1; }
[[ $MAP =~ ^[A-Za-z0-9:/._%-]+$ ]] || stop "MAP must be a city such as Berlin, a Geofabrik region such as north-america/us/delaware, or the address of an .osm.pbf file."
[[ $PROFILE =~ ^(car|bicycle|foot)$ ]] || stop "PROFILE must be car, bicycle or foot."
[[ $REFRESH_DAYS =~ ^[0-9]+$ ]] || stop "REFRESH_DAYS must be a whole number. 0 means never."
[[ $THREADS =~ ^[1-9][0-9]*$ ]] || stop "THREADS must be a whole number."
[[ $API_KEY =~ ^[A-Za-z0-9_-]*$ ]] || stop "API_KEY may contain letters, digits, - and _ only."
case $MAP in
  http://* | https://*) url=$MAP ;;
  */*) url=https://download.geofabrik.de/$MAP-latest.osm.pbf ;;
  *) url=https://download.bbbike.org/osm/bbbike/$MAP/$MAP.osm.pbf ;;
esac
source="$url $PROFILE"
mkdir -p "$DATA" /tmp/osrm

status() {
  printf '{"status":"%s","map":"%s","profile":"%s","map_downloaded":"%s"}\n' \
    "$1" "$url" "$PROFILE" "$(cat "$DATA/current/downloaded" 2>/dev/null)" > /tmp/osrm/status.json
  echo "$1"
}

build() {
  rm -rf "$DATA/new"
  mkdir -p "$DATA/new"
  status "downloading the map"
  curl -fsSL --retry 6 --retry-all-errors -o "$DATA/new/map.osm.pbf" "$url" || {
    status "could not download $url"
    [[ $url == *geofabrik* ]] && echo "Check the name. Geofabrik also refuses some hosting addresses: move the service to another region, or use a city."
    return 1
  }
  status "preparing the map"
  osrm-extract -t "$THREADS" -p "/opt/$PROFILE.lua" "$DATA/new/map.osm.pbf" > /tmp/osrm/build.log 2>&1 &&
    rm "$DATA/new/map.osm.pbf" &&
    osrm-partition -t "$THREADS" "$DATA/new/map.osrm" >> /tmp/osrm/build.log 2>&1 &&
    osrm-customize -t "$THREADS" "$DATA/new/map.osrm" >> /tmp/osrm/build.log 2>&1 ||
    { tail -5 /tmp/osrm/build.log; status "could not prepare the map: not enough memory or disk, or not an .osm.pbf file"; return 1; }
  echo "$source" > "$DATA/new/source"
  date -u +%FT%TZ > "$DATA/new/downloaded"
}

serve() {
  if [[ -n ${routed:-} ]]; then kill "$routed"; wait "$routed"; fi
  if [[ -d $DATA/new ]]; then rm -rf "$DATA/current"; mv "$DATA/new" "$DATA/current"; fi
  # shellcheck disable=SC2086
  osrm-routed --threads "$THREADS" --algorithm mld --ip 127.0.0.1 --port 5000 --verbosity WARNING ${OSRM_OPTIONS:-} "$DATA/current/map.osrm" &
  routed=$!
  status "ready"
}

caddy run --config /app/Caddyfile &
caddy=$!
trap 'kill $caddy ${routed:-} 2>/dev/null; exit 0' TERM INT

rm -rf "$DATA/new"
if [[ $(cat "$DATA/current/source" 2>/dev/null) != "$source" ]]; then
  build || exit 1
fi
serve

tick=0
while sleep 10 & wait $!; do
  kill -0 "$caddy" 2>/dev/null || stop "The web server stopped."
  kill -0 "$routed" 2>/dev/null || stop "OSRM stopped."
  tick=$((tick + 1))
  if ((REFRESH_DAYS > 0 && tick % 360 == 1)); then
    age=$((($(date +%s) - $(stat -c %Y "$DATA/current/downloaded")) / 86400))
    if ((age >= REFRESH_DAYS)); then
      if build; then serve; else status "ready"; echo "The refresh failed, so the old map stays. Next try in an hour."; fi
    fi
  fi
done
