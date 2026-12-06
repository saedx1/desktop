#!/bin/sh
# Runs idle_lock against stubbed xset and xss-lock.
set -u

repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0

stub() { printf '#!/bin/sh\n%s\n' "$2" > "$tmp/$1"; chmod +x "$tmp/$1"; }
stub xset 'echo "$*" > '"$tmp"'/xset.out'
stub xss-lock 'echo "$*" > '"$tmp"'/xss.out'
PATH=$tmp:$PATH

check() {
	if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: got '$2' want '$3'"; fail=1; fi
}
run() { rm -f "$tmp/xset.out" "$tmp/xss.out"; env "$@" sh "$repo/home/.local/bin/idle_lock"; echo "$(cat "$tmp/xset.out" 2>/dev/null)|$(cat "$tmp/xss.out" 2>/dev/null)"; }

check "default is 10 minutes" "$(run -u IDLE_LOCK_MINUTES)" "s 600 0 s noblank|-- lock_screen"
check "custom minutes" "$(run IDLE_LOCK_MINUTES=5)" "s 300 0 s noblank|-- lock_screen"
check "zero disables" "$(run IDLE_LOCK_MINUTES=0)" "|"
check "empty falls back to default" "$(run IDLE_LOCK_MINUTES=)" "s 600 0 s noblank|-- lock_screen"
check "negative falls back to default" "$(run IDLE_LOCK_MINUTES=-3)" "s 600 0 s noblank|-- lock_screen"
check "non-numeric falls back to default" "$(run IDLE_LOCK_MINUTES=abc)" "s 600 0 s noblank|-- lock_screen"
check "decimal falls back to default" "$(run IDLE_LOCK_MINUTES=1.5)" "s 600 0 s noblank|-- lock_screen"
check "huge value still computes" "$(run IDLE_LOCK_MINUTES=1440)" "s 86400 0 s noblank|-- lock_screen"

exit $fail
