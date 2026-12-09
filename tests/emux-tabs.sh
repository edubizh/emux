#!/bin/sh
# tests/emux-tabs.sh — checks emux's tab bar (tmux windows as tabs).
#
# Loads emux.tmux into a PRIVATE tmux server (its own socket, no config) and
# reads back the options, keys and the rendered tab strip — so it never touches
# your tmux session. Needs tmux. Run it from anywhere:  sh tests/emux-tabs.sh
set -u

here=$(CDPATH='' cd "$(dirname "$0")/.." && pwd)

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

work=$(mktemp -d "${TMPDIR:-/tmp}/emux-tabs-test.XXXXXX")
export TMUX_TMPDIR="$work" # private server
unset TMUX
trap 'tmux kill-server 2>/dev/null; tmux -L outer kill-server 2>/dev/null; rm -rf "$work"' EXIT

# fresh <@emux-tabs-position> <@emux-tabs> — a new server with two windows
# (numbered 0 and 1, tmux's default), then emux loaded on top
fresh() {
	tmux kill-server 2>/dev/null
	tmux -f /dev/null new-session -d -s s -x 120 -y 20 -n first 'sleep 300'
	tmux new-window -d -t s -n second 'sleep 300'
	[ -n "$1" ] && tmux set -g @emux-tabs-position "$1"
	[ -n "$2" ] && tmux set -g @emux-tabs "$2"
	bash "$here/emux.tmux"
}
opt() { tmux show -gv "$1"; }
strip() { tmux display -p -t s '#{W:#{E:window-status-format},#{E:window-status-current-format}}'; }

# --- defaults ---
fresh '' ''
check "tabs count from 1"                    1         "$(opt base-index)"
check "tabs renumber when one closes"        on        "$(opt renumber-windows)"
check "existing tabs renumbered from 1"      "1 2"     "$(tmux list-windows -t s -F '#I' | paste -sd' ' -)"
check "bar at the bottom by default"         bottom    "$(opt status-position)"
check "no clock / hostname on the right"     '│'       "$(opt status-right)"
check "left side is just the box edge"       '│'       "$(opt status-left)"
check "bar is 3 rows (a box)"                3         "$(opt status)"

# What you actually see: attach a client to the private server from INSIDE a
# second private tmux, and capture that screen — it includes the inner bar.
screen() { # screen <width>
	tmux -L outer -f /dev/null new-session -d -s "o$1" -x "$1" -y 8 \
		"TMUX= TMUX_TMPDIR='$work' tmux attach -t s"
	sleep 1
	tmux -L outer capture-pane -p -t "o$1" | tail -3
	tmux -L outer kill-session -t "o$1"
}
box="┌──────────────────────────────┐
│ 1 first  2 second            │
└──────────────────────────────┘"
check "bar is drawn as a full box" "$box" "$(screen 32)"
wide=$(screen 70)
check "box fills a wider screen (top)" \
	"┌$(printf '─%.0s' $(seq 1 68))┐" "$(printf '%s\n' "$wide" | sed -n 1p)"
check "box fills a wider screen (bottom)" "└" "$(printf '%s\n' "$wide" | sed -n 3p | cut -c1)"
bash "$here/emux.tmux" # a config reload runs emux.tmux again
check "reloading keeps exactly one box" "$box" "$(screen 32)"
check "tab strip shows number + name" \
	'#[bg=blue,fg=white,bold] 1 first  2 second ' "$(strip)"
tmux rename-window -t s:2 'a-very-long-window-name-here'
check "long tab names are cut at 16 chars" \
	'#[bg=blue,fg=white,bold] 1 first  2 a-very-long-wind ' "$(strip)"

# --- keys: ⌥1–9 jump, ⌥t opens a tab in the current folder ---
check "⌥ 1 jumps to tab 1" "select-window -t :1" "$(tmux list-keys -T root M-1 | sed 's/.*M-1 *//')"
check "⌥ 9 jumps to tab 9" "select-window -t :9" "$(tmux list-keys -T root M-9 | sed 's/.*M-9 *//')"
check "⌥ t opens a new tab here" 'new-window -c "#{pane_current_path}"' \
	"$(tmux list-keys -T root M-t | sed 's/.*M-t *//')"
tmux select-window -t s:1
tmux select-window -t :2
check "jumping to tab 2 works" 2 "$(tmux display -p -t s '#I')"

# --- @emux-tabs-position 'top' ---
fresh top ''
check "@emux-tabs-position top moves the bar up" top "$(opt status-position)"

# --- @emux-tabs 'off' keeps your own bar style, but numbering + keys still apply ---
fresh '' off
check "off: bar style left alone (tmux default right side)" 1 \
	"$(opt status-right | grep -c 'H:%M')"
check "off: tabs still count from 1"  1 "$(opt base-index)"
check "off: ⌥ 1 still bound" "select-window -t :1" "$(tmux list-keys -T root M-1 | sed 's/.*M-1 *//')"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
