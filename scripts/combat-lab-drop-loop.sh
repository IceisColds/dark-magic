#!/bin/sh
# Repeat the combat-lab drop path until a crash, a failed drop suite, or the
# requested number of successful passes. Windowed runs need classic MPQs.
set -eu

root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
cd "$root"

loops=${COMBAT_LAB_DROP_LOOPS:-5}
case "$loops" in
'' | *[!0-9]* | 0)
	echo "COMBAT_LAB_DROP_LOOPS must be a positive integer" >&2
	exit 2
	;;
esac

lua_run='TestLuaSuites/d2legacy/commands/item_pickup$'
lua_run="$lua_run|TestLuaSuites/d2legacy/gameplay/ground_items$"
lua_run="$lua_run|TestLuaSuites/d2legacy/screens/game_world$"

echo "combat-lab drop loop: $loops passes"
pass=1
while [ "$pass" -le "$loops" ]; do
	echo "headless drop suites: pass $pass/$loops"
	go test -count=1 -timeout 120s ./internal/mod/d2legacy -run "$lua_run"
	pass=$((pass + 1))
done

if [ -z "${MPQ_DIRECTORY:-}" ]; then
	echo "windowed combat lab skipped: MPQ_DIRECTORY is unset"
	echo "headless drop loop passed $loops times"
	exit 0
fi

bin=$(mktemp "${TMPDIR:-/tmp}/dark-magic-drop-loop.XXXXXX")
logs=$(mktemp -d "${TMPDIR:-/tmp}/dark-magic-drop-loop-logs.XXXXXX")
cleanup() {
	rm -f "$bin"
	rm -rf "$logs"
}
trap cleanup EXIT

echo "building client without ffmpeg, matching a CGO_ENABLED=0 launch"
CGO_ENABLED=0 go build -o "$bin" ./cmd/client

launch() {
	if [ -z "${DISPLAY:-}" ] && command -v xvfb-run >/dev/null 2>&1; then
		if command -v timeout >/dev/null 2>&1; then
			timeout 90 xvfb-run -a "$bin" "$@"
		else
			xvfb-run -a "$bin" "$@"
		fi
	elif command -v timeout >/dev/null 2>&1; then
		timeout 90 "$bin" "$@"
	else
		"$bin" "$@"
	fi
}

pass=1
while [ "$pass" -le "$loops" ]; do
	capture_dir="$logs/pass-$pass"
	log_file="$logs/pass-$pass.log"
	echo "windowed combat lab drop: pass $pass/$loops"
	set +e
	launch \
		--start-scene combat_lab \
		--fixture-characters 1 \
		--fixture-world-level 2 \
		--fixture-item-drop \
		--capture-dir "$capture_dir" \
		--capture-scenes combat_lab \
		--capture-settle-frames 20 \
		--native-audio=false \
		>"$log_file" 2>&1
	status=$?
	set -e
	if [ "$status" -ne 0 ]; then
		echo "combat lab exited with status $status on pass $pass" >&2
		echo "client log:" >&2
		cat "$log_file" >&2
		exit "$status"
	fi
	pass=$((pass + 1))
done

echo "windowed combat lab drop loop passed $loops times"
