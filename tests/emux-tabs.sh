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
check "no clock / hostname on the right"     ''        "$(opt status-right)"
check "left side is just a space"            ' '       "$(opt status-left)"
check "bar is 1 row"                         on        "$(opt status)"
check "bar is filled in blue by default"     'bg=blue,fg=white' "$(opt status-style)"

# What you actually see: attach a client to the private server from INSIDE a
# second private tmux, and capture that screen's last row (the inner bar),
# colors included (-e) so the fill and the inverted tab show up.
bar() { # bar <width>
	tmux -L outer -f /dev/null new-session -d -s "o$1" -x "$1" -y 8 \
		"TMUX= TMUX_TMPDIR='$work' tmux attach -t s"
	sleep 1
	tmux -L outer capture-pane -e -p -t "o$1" -S 7 -E 7
	tmux -L outer kill-session -t "o$1"
}
esc=$(printf '\033')
row="${esc}[37m${esc}[44m ${esc}[1;7m 1 first ${esc}[0m${esc}[37m${esc}[44m 2 second"
check "bar: blue row, current tab inverted" "$row" "$(bar 40)"
tmux set -g status 3 # an older emux drew a 3-row box; reloading must undo it
bash "$here/emux.tmux"
check "reloading over the old 3-row box gives 1 row" "$row" "$(bar 40)"
check "tab strip shows number + name" \
	'#[reverse,bold] 1 first  2 second ' "$(strip)"
tmux rename-window -t s:2 'a-very-long-window-name-here'
check "long tab names are cut at 16 chars" \
	'#[reverse,bold] 1 first  2 a-very-long-wind ' "$(strip)"

# --- keys: ⌥1–9 jump, ⌥t opens a tab in the current folder ---
check "⌥ 1 jumps to tab 1" "select-window -t :1" "$(tmux list-keys -T root M-1 | sed 's/.*M-1 *//')"
check "⌥ 9 jumps to tab 9" "select-window -t :9" "$(tmux list-keys -T root M-9 | sed 's/.*M-9 *//')"
check "⌥ t opens a new tab here, then asks for its name" \
	'new-window -c "#{pane_current_path}" \; command-prompt -p "name this tab:"' \
	"$(tmux list-keys -T root M-t | sed 's/.*M-t *//; s/:" .*/:"/')"
tmux select-window -t s:1
tmux select-window -t :2
check "jumping to tab 2 works" 2 "$(tmux display -p -t s '#I')"
check "⌥ n goes to the next tab"     next-window     "$(tmux list-keys -T root M-n | sed 's/.*M-n *//')"
check "⌥ b goes back a tab"          previous-window "$(tmux list-keys -T root M-b | sed 's/.*M-b *//')"
tmux next-window -t s
check "next from the last tab wraps to tab 1" 1 "$(tmux display -p -t s '#I')"
tmux previous-window -t s
check "back from tab 1 wraps to the last tab" 2 "$(tmux display -p -t s '#I')"

# --- real keypresses: a client inside a second private tmux, typed into ---
tmux kill-server 2>/dev/null
tmux -f /dev/null new-session -d -s s -x 80 -y 20 -n one 'sleep 300'
tmux new-window -d -t s -n two 'sleep 300'
tmux new-window -d -t s -n three 'sleep 300'
bash "$here/emux.tmux"
tmux -L outer -f /dev/null new-session -d -s keys -x 80 -y 12 \
	"TMUX= TMUX_TMPDIR='$work' tmux attach -t s"
sleep 1
press() { tmux -L outer send-keys -t keys "$@"; sleep 0.5; }
tabs() { tmux list-windows -t s -F '#W' | paste -sd' ' -; }
at() { tmux display -p -t s '#W'; }

press M-1
check "pressing ⌥ 1 jumps to tab 1"            one   "$(at)"
press M-n
check "pressing ⌥ n goes to the next tab"      two   "$(at)"
press M-b
press M-b
check "pressing ⌥ b twice wraps to the last"   three "$(at)"
press M-w
check "⌥ w asks before closing" 1 \
	"$(tmux -L outer capture-pane -p -t keys | grep -c 'close tab "three"? (y/n)')"
press n
check "answering n keeps the tab"              "one two three" "$(tabs)"
press M-w
press y
check "answering y closes the tab"             "one two" "$(tabs)"
press M-t
check "⌥ t asks for the new tab's name" 1 \
	"$(tmux -L outer capture-pane -p -t keys | grep -c 'name this tab:')"
press -l "it's api, a\\b x}y"
press Enter
check "the typed name sticks (spaces, quotes, commas)" "one two it's api, a\\b x}y" "$(tabs)"
check "a named tab keeps its name"             off "$(tmux show -wv -t s automatic-rename)"
press M-t
press Enter
check "Enter on an empty name keeps tmux's own name" on "$(tmux show -wv -t s automatic-rename)"
check "...so the tab is named after its program" "$(tmux display -p -t s '#{pane_current_command}')" "$(at)"
press M-t
press -l zzz
press Escape
sleep 0.5
check "Escape cancels: tab opens, automatic name" 1 "$(tmux display -p -t s '#{automatic-rename}')"
check "...and the typed text is not used"     "one two it's api, a\\b x}y $(at) $(at)" "$(tabs)"
tmux -L outer kill-session -t keys

# --- ⌥ ← / ⌥ → jump by word; they never switch tabs ---
# A shell reads a word jump as ESC b / ESC f — the same bytes as ⌥ b / ⌥ f. So
# the terminal has to send the arrows as real Alt+arrows for tmux to tell ⌥ ←
# from ⌥ b, and emux then hands the pane the ESC b / ESC f it understands.
# Tab "two" runs `cat -v`, whose tty echoes exactly what the pane was sent.
tmux kill-server 2>/dev/null
tmux -f /dev/null new-session -d -s s -x 80 -y 20 -n one 'sleep 300'
tmux new-window -t s -n two 'cat -v'
tmux new-window -d -t s -n three 'sleep 300'
bash "$here/emux.tmux"
tmux -L outer -f /dev/null new-session -d -s keys -x 80 -y 12 \
	"TMUX= TMUX_TMPDIR='$work' tmux attach -t s"
sleep 1
sent() { tmux capture-pane -p -t s:2 | tr -d '\n'; }

press -H 1b 5b 31 3b 33 44 # ESC [1;3D — Alt+Left
check "⌥ ← stays on the tab"                    two        "$(at)"
check "⌥ ← reaches the shell as back-a-word"    '^[b'      "$(sent)"
press -H 1b 5b 31 3b 33 43 # ESC [1;3C — Alt+Right
check "⌥ → reaches the shell as forward-a-word" '^[b^[f'   "$(sent)"
press -H 1b 1b 5b 44 # ESC ESC [D — the other way terminals spell Alt+Left
check "⌥ ← spelled ESC ESC [D works too"        '^[b^[f^[b' "$(sent)"
check "...and the tab never changed"            two        "$(at)"
press M-b
check "⌥ b still goes back a tab"               one        "$(at)"
tmux -L outer kill-session -t keys

# --- @emux-tabs-position 'top' ---
fresh top ''
check "@emux-tabs-position top moves the bar up" top "$(opt status-position)"

# --- @emux-tabs-color picks the bar's color ---
tmux set -g @emux-tabs-color colour208
bash "$here/emux.tmux"
check "@emux-tabs-color fills the bar" 'bg=colour208,fg=white' "$(opt status-style)"

# --- @emux-tabs 'off' keeps your own bar style, but numbering + keys still apply ---
fresh '' off
check "off: bar style left alone (tmux default right side)" 1 \
	"$(opt status-right | grep -c 'H:%M')"
check "off: tabs still count from 1"  1 "$(opt base-index)"
check "off: ⌥ 1 still bound" "select-window -t :1" "$(tmux list-keys -T root M-1 | sed 's/.*M-1 *//')"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
