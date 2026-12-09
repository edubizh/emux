#!/usr/bin/env bash
#
# emux.tmux — Tmux Plugin Manager (TPM) entry point.
#
# TPM runs this file after cloning the repo. It installs every emux keybinding
# against the running tmux server. The clockwise-cycle binding points straight
# at this plugin's own bundled helper, so there is nothing to install by hand.

CURRENT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
CYCLE="$CURRENT_DIR/bin/emux-pane-cycle"
GRID_ROTATE="$CURRENT_DIR/bin/emux-grid-rotate"

# --- Split panes (no prefix) ---
tmux bind-key -n M-. split-window -h -c "#{pane_current_path}"   # side by side
tmux bind-key -n M-, split-window -v -c "#{pane_current_path}"   # stacked

# --- Navigate: Option+Tab = next pane CLOCKWISE (see bin/emux-pane-cycle) ---
tmux bind-key -n M-Tab run-shell "$CYCLE"

# --- Move: Option+q = MOVE the current pane one slot clockwise (swap + follow) ---
# The "move" twin of Option+Tab: it walks the pane around the grid in the same
# clockwise order, so you can shuffle e.g. ticker panes into place. Option+Shift+q
# (M-Q) walks it the other way (counter-clockwise). See bin/emux-pane-cycle's
# move mode.
tmux bind-key -n M-q run-shell "$CYCLE move"
tmux bind-key -n M-Q run-shell "$CYCLE move -r"

# --- Resize panes (no prefix) ---
# NB: ';' is tmux's command separator, so an unescaped "M-;" ends the bind-key
# command early ("unknown key: M-") and the binding is silently dropped. Escape
# it as 'M-\;' so tmux binds the Option+; key instead of splitting the command.
tmux bind-key -n 'M-\;' resize-pane -L 5
tmux bind-key -n "M-'" resize-pane -R 5
tmux bind-key -n M-Up   resize-pane -U 5
tmux bind-key -n M-Down resize-pane -D 5

# --- Resize a whole vertical wall together, keeping a grid aligned ---
# Option+Shift+; / Option+Shift+'  (i.e. M-: / M-") move every pane sharing the
# wall, so e.g. both right-column panes of a 2x2 slide together. See
# bin/emux-resize-wall.
tmux bind-key -n "M-:" run-shell "$CURRENT_DIR/bin/emux-resize-wall L"
tmux bind-key -n 'M-"' run-shell "$CURRENT_DIR/bin/emux-resize-wall R"

# --- Snap panes to an even grid; press again to rotate panes through the cells ---
# First press tidies to the even `tiled` grid (as before); once it's already
# even, each press rotates the panes one cell so their contents slide around the
# grid while the layout stays put. See bin/emux-grid-rotate.
tmux bind-key -n M-= run-shell "$GRID_ROTATE"

# --- Tabs: tmux windows as a navigation bar ---
# A tmux "window" is a tab: it fills the screen, and the status bar lists them.
# Tabs count from 1 so ⌥1 is the first tab, and close up gaps when one closes.
tmux set -g base-index 1
tmux set -g renumber-windows on
for s in $(tmux list-sessions -F '#{session_id}' 2>/dev/null); do
	tmux move-window -r -t "$s" # renumber tabs that already exist (0,1 -> 1,2)
done

# The bar itself: one row, filled in with a color (blue by default), listing
# just the tabs — the current one inverted (blue on white) so it stands out,
# names cut at 16 chars, no clock or hostname:
#    1 claude  2 b3  3 zsh
# Options (in ~/.tmux.conf, before TPM's `run` line):
#   set -g @emux-tabs-position 'top'   # bar at the top (default: bottom)
#   set -g @emux-tabs-color 'magenta'  # bar color (default: blue); any tmux
#                                      # color: red, colour208, '#ff8800', ...
#   set -g @emux-tabs 'off'            # keep your own bar style (keys still work)
if [ "$(tmux show -gqv @emux-tabs)" != off ]; then
	position=$(tmux show -gqv @emux-tabs-position)
	[ "$position" = top ] || position=bottom
	color=$(tmux show -gqv @emux-tabs-color)
	[ -n "$color" ] || color=blue
	tmux set -gu status-format # tmux's own single row (undoes older multi-row bars)
	tmux set -g status on
	tmux set -g status-position "$position"
	tmux set -g status-justify left
	tmux set -g status-style "bg=$color,fg=white"
	tmux set -g status-left ' '
	tmux set -g status-right ''
	tmux set -g window-status-separator ''
	tmux set -g window-status-style default
	tmux set -g window-status-current-style default
	tmux set -g window-status-format ' #I #{=16:window_name} '
	tmux set -g window-status-current-format '#[reverse,bold] #I #{=16:window_name} '
fi

# Option+1..9 = jump to that tab; Option+n / Option+b = next / back (wraps
# around); Option+t = new tab in the current folder, then asks for its name
# (Enter on an empty name keeps tmux's automatic one); Option+w = close this
# tab, after a y/n prompt (closing a tab kills everything running in it).
for i in 1 2 3 4 5 6 7 8 9; do
	tmux bind-key -n "M-$i" select-window -t ":$i"
done
tmux bind-key -n M-n next-window
tmux bind-key -n M-b previous-window
tmux bind-key -n M-t new-window -c "#{pane_current_path}" '\;' \
	command-prompt -p 'name this tab:' \
	"rename-window -- \"%%\" ; if -F '#{==:#{window_name},}' 'setw automatic-rename on'"
tmux bind-key -n M-w confirm-before -p 'close tab "#W"? (y/n)' kill-window

# --- Word jumps: Option+Left / Option+Right move by word, never switch tabs ---
# A shell reads a word jump as ESC b / ESC f — the very bytes Option+b /
# Option+f send — and macOS terminals send the arrows that way too, so tmux
# sees Option+Left as M-b and goes back a tab. Nothing in tmux can tell the two
# apart; the terminal has to send the arrows as real Alt+arrows (see the
# README's Requirements). When it does, hand the pane the ESC b / ESC f it
# understands, so word jumps work in any shell with no shell config.
tmux bind-key -n M-Left send-keys M-b
tmux bind-key -n M-Right send-keys M-f
