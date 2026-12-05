#!/bin/sh
# Godot smoke test: a bot plays 4 short runs (autoplay_test.gd, at most MAX_BOSS bosses each).
# Prints a summary; exits 1 on any script error, failed assert or missing run.
# Usage (Git Bash, from anywhere): sh scripts/tests/smoke.sh
# Set GODOT to your console executable if it isn't at the default path.
GODOT="${GODOT:-D:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/../.." || exit 1
OUT="$(mktemp)"
start=$(date +%s)
timeout 300 "$GODOT" --headless --path . --script res://scripts/tests/autoplay_test.gd > "$OUT" 2>&1
echo "took $(( $(date +%s) - start ))s"
grep -E "run [0-9] over" "$OUT" | cut -c1-90
grep -E "decks built:|artefacts used|trouble:|group attacks|betting rounds|effect cards|buy-backs|shop buys|map pickups|frame limit" "$OUT" | cut -c1-160
if grep -qE "SCRIPT ERROR|Parse Error|Assertion failed|frame limit" "$OUT"; then
	grep -m 8 -E -A2 "SCRIPT ERROR|Parse Error|Assertion failed" "$OUT"
	echo "SMOKE TEST FAILED (full log: $OUT)"
	exit 1
fi
if [ "$(grep -c "run [0-9] over" "$OUT")" -ne 4 ]; then
	tail -20 "$OUT"
	echo "SMOKE TEST FAILED: not all 4 runs finished (full log: $OUT)"
	exit 1
fi
rm -f "$OUT"
echo "SMOKE TEST OK"
