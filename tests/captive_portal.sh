#!/bin/sh
# Runs captive_portal against stubbed nmcli, curl, dunstify and browser.
set -u

repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0

stub() { printf '#!/bin/sh\n%s\n' "$2" > "$tmp/$1"; chmod +x "$tmp/$1"; }
stub nmcli 'case "$1" in
monitor) n=$(cat '"$tmp"'/events); while [ "$n" -gt 0 ]; do echo "wlan0: connected"; n=$((n-1)); done ;;
*) s=$(sed -n 1p '"$tmp"'/states); [ -n "$s" ] || s=$(cat '"$tmp"'/last); echo "$s" > '"$tmp"'/last; sed -i 1d '"$tmp"'/states; echo "$s" ;;
esac'
stub curl 'cat '"$tmp"'/redirect'
stub dunstify 'echo "$*" >> '"$tmp"'/popups'
stub browser 'echo "$*" >> '"$tmp"'/opened'
PATH=$tmp:$PATH
export BROWSER=browser

check() {
	if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: got '$2' want '$3'"; fail=1; fi
}
# run <events> <redirect> <state>...: one initial read plus one per event
run() {
	ev=$1 redir=$2; shift 2
	rm -f "$tmp/popups" "$tmp/opened" "$tmp/last"
	echo "$ev" > "$tmp/events"; printf '%s' "$redir" > "$tmp/redirect"
	printf '%s\n' "$@" > "$tmp/states"
	timeout 2 sh "$repo/home/.local/bin/captive_portal" >/dev/null 2>&1
	sleep 0.2
	echo "$(cat "$tmp/opened" 2>/dev/null | tr '\n' ' ')"
}

check "portal opens the redirect url" "$(run 1 http://login.example/auth full portal)" "http://login.example/auth "
check "popup names the portal" "$(cat "$tmp/popups")" "-a Network Captive portal Opening the sign-in page"
check "online does nothing" "$(run 2 '' full full full)" ""
check "no popup when online" "$(cat "$tmp/popups" 2>/dev/null)" ""
check "empty redirect falls back to the probe" "$(run 1 '' full portal)" "http://neverssl.com "
check "non-http redirect is refused" "$(run 1 'javascript:alert(1)' full portal)" "http://neverssl.com "
check "option-like redirect is refused" "$(run 1 '--help' full portal)" "http://neverssl.com "
check "portal at startup opens once" "$(run 0 http://p.example/ portal)" "http://p.example/ "
check "staying in portal opens once" "$(run 3 http://p.example/ full portal portal portal)" "http://p.example/ "
check "portal, online, portal opens twice" "$(run 3 http://p.example/ full portal full portal)" "http://p.example/ http://p.example/ "
check "limited and none states do nothing" "$(run 2 http://p.example/ none limited none)" ""

exit $fail
