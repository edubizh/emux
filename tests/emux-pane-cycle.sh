#!/bin/sh
# tests/emux-pane-cycle.sh — checks for bin/emux-pane-cycle (⌥ Tab, ⌥ q, ⌥ ⇧ q).
#
# Offline: drives the helper through its test hooks (EMUX_PANES / EMUX_CUR /
# EMUX_PRINT), so no tmux is needed. `move` is simulated the way tmux does it:
# the slots stay put and the two pane ids swap places.
# Run it from anywhere:  sh tests/emux-pane-cycle.sh
set -u

here=$(CDPATH='' cd "$(dirname "$0")/.." && pwd)
C="$here/bin/emux-pane-cycle"

pass=0
fail=0
check() { # check <description> <expected> <actual>
	if [ "$2" = "$3" ]; then
		pass=$((pass + 1))
		printf 'ok   - %s\n' "$1"
	else
		fail=$((fail + 1))
		printf 'FAIL - %s\n       want: [%s]\n       got:  [%s]\n' "$1" "$2" "$3"
	fi
}

# panes <geometry> <ids> — join slot geometry ("left top w h" lines) with ids
panes() {
	printf '%s\n' "$1" | awk -v ids="$2" 'BEGIN { split(ids, I, " ") } { print I[NR], $0 }'
}

# walk <geometry> <dir> — press `move` once per slot on the pane in slot 1 and
# print the slot it lands in after each press (one lap must visit every slot).
walk() {
	n=$(printf '%s\n' "$1" | wc -l | tr -d ' ')
	ids=$(awk -v n="$n" 'BEGIN { for (i = 1; i <= n; i++) printf "%%%d ", i - 1 }')
	out=''
	i=0
	while [ "$i" -lt "$n" ]; do
		nxt=$(EMUX_PANES="$(panes "$1" "$ids")" EMUX_CUR=%0 EMUX_PRINT=1 "$C" move ${2:+"$2"})
		ids=$(printf '%s' "$ids" | awk -v a=%0 -v b="$nxt" '{
			for (i = 1; i <= NF; i++) { if ($i == a) $i = b; else if ($i == b) $i = a }
			print }')
		slot=$(printf '%s' "$ids" | awk '{ for (i = 1; i <= NF; i++) if ($i == "%0") print i }')
		out="$out$slot "
		i=$((i + 1))
	done
	printf '%s' "${out% }"
}

grid="0 0 40 12
41 0 39 12
0 13 40 11
41 13 39 11"
column="0 0 80 8
0 9 80 8
0 18 80 8"
lshape="0 0 40 24
41 0 39 11
41 12 39 12"

# --- ⌥ Tab: clockwise focus around a 2x2 (TL -> TR -> BR -> BL) ---
P=$(panes "$grid" "%0 %1 %2 %3")
order=''
cur=%0
for _ in 1 2 3 4; do
	cur=$(EMUX_PANES="$P" EMUX_CUR=$cur EMUX_PRINT=1 "$C")
	order="$order$cur "
done
check "2x2: Tab walks the edges clockwise" "%1 %3 %2 %0" "${order% }"
check "2x2: Shift-Tab goes the other way" "%2" "$(EMUX_PANES="$P" EMUX_CUR=%0 EMUX_PRINT=1 "$C" -r)"
check "single pane: stays put" "%0" "$(EMUX_PANES='%0 0 0 80 24' EMUX_CUR=%0 EMUX_PRINT=1 "$C")"

# --- ⌥ q / ⌥ ⇧ q: one lap visits every slot, never bouncing between two ---
check "2x2: move walks clockwise"            "2 4 3 1" "$(walk "$grid")"
check "2x2: move -r walks counter-clockwise" "3 4 2 1" "$(walk "$grid" -r)"
# A stacked column puts two pane centers on the same angle. Tie-breaking by
# pane id made the order change after every swap, so move bounced 2 <-> 3.
check "stacked column: move visits every slot"    "2 3 1" "$(walk "$column")"
check "stacked column: move -r visits every slot" "3 2 1" "$(walk "$column" -r)"
check "full-height left + stacked right: move"    "2 3 1" "$(walk "$lshape")"
check "full-height left + stacked right: move -r" "3 2 1" "$(walk "$lshape" -r)"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
