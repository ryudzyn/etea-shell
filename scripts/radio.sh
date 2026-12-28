#!/usr/bin/env bash
# Live radio stations with a place on the map, for the Pult's radio globe. They come from
# radio-browser.info (an open, community-kept catalogue, no account), the most listened to
# first, and are kept in a cache for a week. Russian stations are left out.
#   radio.sh
# Prints a JSON array of [name, url, lat, lon, country, state, tags, bitrate]. Exits 0 when
# there is a list (even an old one), 2 when there is none and the catalogue can't be reached.
cache="${XDG_CACHE_HOME:-$HOME/.cache}/etea"
file="$cache/radio.json"
mkdir -p "$cache"

if [[ -s "$file" && -n "$(find "$file" -mtime -7)" ]]; then
    cat "$file"
    exit 0
fi

# The catalogue has several mirrors; any that answers will do
for server in de1 de2 fi1 nl1 at1; do
    if curl -fs --max-time 60 -A "ETEA Shell (https://github.com/ryudzyn/etea-shell)" \
        "https://$server.api.radio-browser.info/json/stations/search?has_geo_info=true&hidebroken=true&order=clickcount&reverse=true&limit=10000" |
        jq -c '[.[] | select(.countrycode != "RU" and (.url_resolved // "") != "")
                | [.name, .url_resolved, (.geo_lat * 100 | round / 100), (.geo_long * 100 | round / 100),
                   .country, .state, (.tags | split(",") | .[:3] | join(", ")), .bitrate]]' >"$file.tmp" &&
        [[ "$(jq length "$file.tmp")" -gt 100 ]]; then
        mv "$file.tmp" "$file"
        cat "$file"
        exit 0
    fi
done
rm -f "$file.tmp"

# Offline: an old list is better than none
if [[ -s "$file" ]]; then
    cat "$file"
    exit 0
fi
exit 2
