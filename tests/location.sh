#!/bin/sh
# Runs set_location, weather, salah_times and the prayer block against stubbed curl and salah_times.
set -u

repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0
export XDG_CONFIG_HOME=$tmp/cfg XDG_CACHE_HOME=$tmp/cache
loc=$XDG_CONFIG_HOME/statusbar-local/location
PATH=$tmp/bin:$repo/home/.local/bin:$PATH
mkdir -p "$tmp/bin"

stub() { printf '#!/bin/sh\n%s\n' "$2" > "$tmp/bin/$1"; chmod +x "$tmp/bin/$1"; }
check() {
	if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: got '$2' want '$3'"; fail=1; fi
}

cat > "$tmp/geo.json" <<'J'
{"results":[
{"name":"Burlington","admin1":"Vermont","country":"United States","country_code":"US","latitude":44.47,"longitude":-73.21},
{"name":"Burlington","admin1":"North Carolina","country":"United States","country_code":"US","latitude":36.09,"longitude":-79.44},
{"name":"O'Brien","admin1":"Ontario","country":"Canada","country_code":"CA","latitude":1.5,"longitude":-2.5}]}
J
cat > "$tmp/wttr.json" <<'J'
{"current_condition":[{"temp_C":"-3","temp_F":"27","FeelsLikeC":"-6","FeelsLikeF":"21","windspeedMiles":"6","humidity":"80","windspeedKmph":"9","winddir16Point":"N","weatherDesc":[{"value":"Light snow "}]}],
"weather":[{"date":"2026-11-19","hourly":[{"time":"0","tempC":"-3","tempF":"27","chanceofrain":"5","weatherDesc":[{"value":"Clear "}]}]},
{"date":"2026-11-20","mintempC":"-4","maxtempC":"2","mintempF":"25","maxtempF":"36","hourly":[{"chanceofrain":"10"},{"chanceofrain":"20"},{"chanceofrain":"0"},{"chanceofrain":"0"},{"chanceofrain":"0","weatherDesc":[{"value":"Sunny"}]}]}]}
J
stub curl 'echo "$*" >> '"$tmp"'/curl.log
case "$*" in
*geocoding*) [ -f '"$tmp"'/geo_down ] && exit 22; cat '"$tmp"'/geo.json ;;
*wttr.in*) [ -f '"$tmp"'/wttr_down ] && exit 22; if [ -f '"$tmp"'/wttr_bad ]; then echo "{}"; else cat '"$tmp"'/wttr.json; fi ;;
esac'

# set_location
stub fzf '[ -f '"$tmp"'/pick ] && cat '"$tmp"'/pick'
sh "$repo/home/.local/bin/set_location" >/dev/null 2>&1
check "picker cancelled exits 1" "$?" 1
check "picker cancelled writes nothing" "$(ls "$loc" 2>/dev/null | wc -l | tr -d ' ')" 0
printf 'Burlington, North Carolina, United States\tBurlington\t36.09\t-79.44\n' > "$tmp/pick"
sh "$repo/home/.local/bin/set_location" >/dev/null
check "picker choice is saved" "$(. "$loc"; echo "$LOC_CITY $LOC_LAT $LOC_LON")" "Burlington 36.09 -79.44"
rm "$tmp/pick"
check "--search lists labelled matches" "$(sh "$repo/home/.local/bin/set_location" --search 'Burlington, Vermont' | cut -f1-2)" "$(printf 'Burlington, Vermont, United States\tBurlington')"
check "--search with no query is empty" "$(sh "$repo/home/.local/bin/set_location" --search '')" ""
check "--search counts every match" "$(sh "$repo/home/.local/bin/set_location" --search 'Burlington' | wc -l | tr -d ' ')" 3
sh "$repo/home/.local/bin/set_location" "Burlington" >/dev/null
check "set_location takes the first match" "$(. "$loc"; echo "$LOC_CITY $LOC_LAT $LOC_LON")" "Burlington 44.47 -73.21"
sh "$repo/home/.local/bin/set_location" "Burlington, North Carolina" >/dev/null
check "set_location narrows by region" "$(. "$loc"; echo "$LOC_LAT $LOC_LON")" "36.09 -79.44"
sh "$repo/home/.local/bin/set_location" "burlington,nc" >/dev/null 2>&1
check "set_location region must match name text" "$?" 1
check "set_location region is a prefix match, not a substring" "$(sh "$repo/home/.local/bin/set_location" "Burlington, orth" >/dev/null 2>&1; echo $?)" 1
sh "$repo/home/.local/bin/set_location" "Obrien, Ontario" >/dev/null
check "set_location quotes names safely" "$(. "$loc"; echo "$LOC_CITY")" "O'Brien"
cp "$loc" "$tmp/loc.keep"
sh "$repo/home/.local/bin/set_location" "Nowhere, Mars" >/dev/null 2>&1
check "set_location no match exits 1" "$?" 1
check "set_location no match keeps the old file" "$(cat "$loc")" "$(cat "$tmp/loc.keep")"
touch "$tmp/geo_down"
sh "$repo/home/.local/bin/set_location" "Burlington" >/dev/null 2>&1
check "set_location offline exits 1" "$?" 1
rm "$tmp/geo_down"

# weather and salah_times with no location do nothing
rm -f "$loc"; : > "$tmp/curl.log"
check "weather bar is empty without a location" "$(weather bar)" ""
check "weather popup says how to set one" "$(weather popup)" "Run: set_location 'City'"
salah_times >/dev/null 2>&1
check "salah_times exits 1 without a location" "$?" 1
check "nothing fetched without a location" "$(wc -c < "$tmp/curl.log" | tr -d ' ')" 0

# weather
sh "$repo/home/.local/bin/set_location" "Burlington, North Carolina" >/dev/null
check "weather bar text" "$(weather bar | tr '\003\004' '<>')" "<󰖘> -3°C"
check "weather popup shows the saved city" "$(weather popup | sed -n 1p | sed 's/\x1b\[[0-9;]*m//g')" "Weather  Burlington"
check "weather popup current line" "$(weather popup | sed -n 3p)" "󰖘  -3°C  Light snow"
check "weather popup next days row" "$(weather popup | grep -c 'Fri 20')" 1
check "weather requests the saved coordinates" "$(grep -c 'wttr.in/36.09,-79.44' "$tmp/curl.log")" 1
check "weather fetches once for bar and popup" "$(grep -c wttr.in "$tmp/curl.log")" 1
check "weather popup metric wind" "$(weather popup | sed -n 4p)" "󰔏 -6°C   󰖎 80%   󰖝 9 km/h N"
echo imperial > "$XDG_CONFIG_HOME/statusbar-local/units"
check "weather bar imperial" "$(weather bar | tr '\003\004' '<>')" "<󰖘> +27°F"
check "weather popup imperial wind" "$(weather popup | sed -n 4p)" "󰔏 21°F   󰖎 80%   󰖝 6 mph N"
check "weather popup imperial next day" "$(weather popup | grep -c '25° / 36°F')" 1
echo bogus > "$XDG_CONFIG_HOME/statusbar-local/units"
check "weather falls back to metric on bad units" "$(weather bar | tr '\003\004' '<>')" "<󰖘> -3°C"
rm "$XDG_CONFIG_HOME/statusbar-local/units"
touch -d '2 hours ago' "$XDG_CACHE_HOME/statusbar_weather.json"
touch "$tmp/wttr_down"
check "weather serves stale cache when offline" "$(weather bar | tr '\003\004' '<>')" "<󰖘> -3°C"
touch -d '2 days ago' "$XDG_CACHE_HOME/statusbar_weather.json"
check "weather hides a day-old cache when offline" "$(weather bar)" ""
rm "$tmp/wttr_down"
rm "$XDG_CACHE_HOME/statusbar_weather.json"; touch "$tmp/wttr_bad"
check "weather ignores a response without data" "$(weather bar)" ""
check "weather does not cache a bad response" "$(ls "$XDG_CACHE_HOME"/statusbar_weather.json* 2>/dev/null | wc -l | tr -d ' ')" 0
rm "$tmp/wttr_bad"
sh "$repo/home/.local/bin/set_location" "Burlington" >/dev/null
check "set_location clears the weather cache" "$(ls "$XDG_CACHE_HOME"/statusbar_weather.json 2>/dev/null | wc -l | tr -d ' ')" 0

# prayer block
mkdir -p "$XDG_CACHE_HOME/salah"
prayer() { sh "$repo/home/.config/statusbar/scripts/prayer" | tr '\003\004' '<>'; }
stub notify-send 'echo "$*" >> '"$tmp"'/notified.log'
stub salah_times '[ -s '"$tmp"'/times ] && cat '"$tmp"'/times'
check "prayer is empty without times" "$(prayer)" ""
printf 'Fajr 00:01\nSunrise 00:02\nDhuhr 00:03\nAsr 00:04\nMaghrib 00:05\nIsha 00:06\n' > "$tmp/times"
if [ "$(date +%H%M)" -gt 0010 ]; then
	case "$(prayer)" in "<󱠧> Fajr in "*) echo "ok   prayer wraps to tomorrow's Fajr" ;; *) echo "FAIL prayer wrap: $(prayer)"; fail=1 ;; esac
	check "prayer does not notify for an old prayer" "$(cat "$tmp/notified.log" 2>/dev/null)" ""
else echo "skip prayer wrap (too close to midnight)"; fi
printf 'Fajr 00:01\nSunrise 00:02\nDhuhr 00:03\nAsr 00:04\nMaghrib 00:05\nIsha 23:59\n' > "$tmp/times"
if [ "$(date +%H%M)" -lt 2358 ]; then
	case "$(prayer)" in "<󱠧> Isha in "*) echo "ok   prayer picks the next time today" ;; *) echo "FAIL prayer next: $(prayer)"; fail=1 ;; esac
fi
now=$(date +%H:%M)
printf 'Fajr 00:01\nDhuhr %s\nIsha 23:59\n' "$now" > "$tmp/times"
prayer >/dev/null; prayer >/dev/null
check "prayer notifies once when a time arrives" "$(wc -l < "$tmp/notified.log" | tr -d ' ')" 1

exit $fail
