#!/bin/sh
# tests/emux-b3.sh — checks for bin/emux (the front door + `emux b3`).
#
# Runs `emux b3` against a PRIVATE tmux server (its own socket, no config), with
# a fake ticker that just sleeps — so it never touches your tmux session and
# never hits the network. Needs tmux. Run it from anywhere:  sh tests/emux-b3.sh
set -u

here=$(CDPATH='' cd "$(dirname "$0")/.." && pwd)
E="$here/bin/emux"

pass=0
fail=0
# check <description> <expected> <actual>  (exact match)
check() {
	if [ "$2" = "$3" ]; then
		pass=$((pass + 1))
		printf 'ok   - %s\n' "$1"
	else
		fail=$((fail + 1))
		printf 'FAIL - %s\n       want: [%s]\n       got:  [%s]\n' "$1" "$2" "$3"
	fi
}

work=$(mktemp -d "${TMPDIR:-/tmp}/emux-b3-test.XXXXXX")
export TMUX_TMPDIR="$work" # private server: $work/tmux-<uid>/default
unset TMUX
cleanup() {
	tmux kill-server 2>/dev/null
	rm -rf "$work"
}
trap cleanup EXIT

fake="$work/fake-ticker"
printf '#!/bin/sh\nexec sleep 300\n' >"$fake"
chmod +x "$fake"

# --- front door: no args -> usage; anything else -> the real emux-ticker ---
"$E" >/dev/null 2>&1
check "no args exits 2 (usage)" 2 "$?"
check "pair passes through to emux-ticker" BTC "$(EMUX_PRINT_BASE=1 "$E" btcusd)"
ln -s "$E" "$work/emux"
check "works through a PATH symlink" ETH "$(EMUX_PRINT_BASE=1 "$work/emux" ethusd)"

# panes <target-window> — "left,top,height,pair" per pane, sorted by position
panes() {
	tmux list-panes -t "$1" -F '#{pane_left} #{pane_top} #{pane_height} #{pane_start_command}' |
		sort -n -k1,1 -k2,2 |
		awk '{ c = $0; sub(/^[0-9]+ [0-9]+ [0-9]+ /, "", c); n = split(c, w, /[ "]+/)
			p = w[n]; if (p == "") p = w[n - 1]
			printf "%s%s,%s,%s,%s", (NR > 1 ? " " : ""), $1, $2, $3, p }'
}
# check_layout <label> <target-window>
check_layout() {
	got=$(panes "$2")
	# The private server's default size is 80x24 (the window may report 24 or 23
	# rows depending on the status line), so compare shape, not exact numbers.
	shape=$(printf '%s' "$got" | awk '{
		split($1, a, ","); split($2, b, ","); split($3, c, ",")
		ok = (NF == 3 && a[1] == 0 && a[2] == 0 && b[1] > 0 && b[2] == 0 &&
			c[1] == b[1] && c[2] > 0 && a[3] == b[3] + c[3] + 1)
		print (ok ? "btc-left eth-top-right sol-bottom-right" : "bad")
		print a[4], b[4], c[4] }')
	check "$1: BTC full-height left, ETH/SOL stacked right" \
		"btc-left eth-top-right sol-bottom-right" "$(printf '%s\n' "$shape" | sed -n 1p)"
	check "$1: panes run btcusd / ethusd / solusd" \
		"btcusd ethusd solusd" "$(printf '%s\n' "$shape" | sed -n 2p)"
}

# --- inside tmux: opens a b3 window, focus on BTC; a second run doesn't duplicate ---
tmux -f /dev/null new-session -d -s main -x 80 -y 24
sock="$work/tmux-$(id -u)/default"
sid=$(tmux display-message -p -t main '#{session_id}')
in_tmux() { TMUX="$sock,0,${sid#\$}" EMUX_TICKER="$fake" "$E" b3; }

in_tmux
check_layout "inside tmux" "main:=b3"
check "inside tmux: focus starts on BTC" btcusd \
	"$(tmux display-message -p -t 'main:=b3' '#{pane_start_command}' | tr -d '"' | awk '{ print $NF }')"
in_tmux
check "inside tmux: second run reuses the window" 1 \
	"$(tmux list-windows -t main -F '#{window_name}' | grep -cx b3)"

# --- outside tmux: builds a b3 session; a second run doesn't duplicate ---
EMUX_TICKER="$fake" EMUX_NO_ATTACH=1 "$E" b3
check_layout "outside tmux" "=b3:=b3"
EMUX_TICKER="$fake" EMUX_NO_ATTACH=1 "$E" b3
check "outside tmux: second run reuses the session" "1 1" \
	"$(tmux list-sessions -F '#{session_name}' | grep -cx b3) $(tmux list-windows -t =b3 | wc -l | tr -d ' ')"

# tagged <session> — id of the window emux b3 made there (tagged @emux-b3)
tagged() { tmux list-windows -t "$1" -F '#{window_id} #{@emux-b3}' | awk '$2 == 1 { print $1; exit }'; }

# --- a plain tab the user happened to name b3 doesn't block (or get reused) ---
tmux new-session -d -s other -n b3
sid=$(tmux display-message -p -t other '#{session_id}')
in_tmux
w=$(tagged other)
check "own b3 tab: a real b3 window is opened next to it" "2" \
	"$(tmux list-windows -t other | wc -l | tr -d ' ')"
check_layout "own b3 tab" "${w:-none}"
in_tmux
check "own b3 tab: second run reuses the real window" "2" \
	"$(tmux list-windows -t other | wc -l | tr -d ' ')"

# --- outside tmux: a b3 session emux didn't make gets a real b3 window added ---
tmux kill-session -t =b3
tmux new-session -d -s b3 -n b3
EMUX_TICKER="$fake" EMUX_NO_ATTACH=1 "$E" b3
w=$(tagged "=b3")
check_layout "own b3 session" "${w:-none}"
EMUX_TICKER="$fake" EMUX_NO_ATTACH=1 "$E" b3
check "own b3 session: second run reuses the real window" "2" \
	"$(tmux list-windows -t =b3 | wc -l | tr -d ' ')"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
