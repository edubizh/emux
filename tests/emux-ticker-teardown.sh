#!/bin/sh
# tests/emux-ticker-teardown.sh — however a ticker tile stops, it must leave
# nothing behind: no feed loops, pollers, websocat or jq.
#
# Runs real emux-ticker tiles as the panes' own processes (how `emux b3` starts
# them) on a PRIVATE tmux server, with fake `websocat` / `curl` on PATH so there
# is no network. Each round opens a window of 3 tiles, stops them one way —
# closing the window, pressing `q`, or Ctrl-C — and checks that every process
# of every tile is gone. Needs tmux.
# Run it from anywhere:  sh tests/emux-ticker-teardown.sh
set -u

here=$(CDPATH='' cd "$(dirname "$0")/.." && pwd)
T="$here/bin/emux-ticker"
rounds=${ROUNDS:-2} # window-close rounds (it used to leak every time; 2 is plenty)

work=$(mktemp -d "${TMPDIR:-/tmp}/emux-teardown-test.XXXXXX")
export TMUX_TMPDIR="$work" # private server
unset TMUX
cleanup() {
	tmux kill-server 2>/dev/null
	rm -rf "$work"
}
trap cleanup EXIT

# --- fakes: a websocat that streams a price for every vendor, a canned curl ---
mkdir "$work/bin"
cat >"$work/bin/websocat" <<'EOF'
#!/bin/sh
while :; do
	printf '%s\n' '{"events":[{"side":"bid","price":"100"}]}' \
		'{"type":"ticker","price":"101"}' '{"channel":"ticker","data":[{"last":102}]}'
	sleep 0.2
done
EOF
cat >"$work/bin/curl" <<'EOF'
#!/bin/sh
for u; do :; done # the URL is the last argument
case $u in
*/symbols) echo '["btcusd","ethusd","solusd"]' ;;
*) echo '{}' ;;
esac
EOF
chmod +x "$work/bin/websocat" "$work/bin/curl"

tmux -f /dev/null new-session -d -s main -x 120 -y 40

pass=0
fail=0

# round <label> <how: close|q|ctrl-c>
round() {
	# `env PATH=…` execs the ticker, so each tile is still its pane's own
	# process (session leader) — and its pid is its process group.
	tmux new-window -d -t main -n tiles env "PATH=$work/bin:$PATH" "$T" btcusd
	tmux split-window -d -h -t main:tiles env "PATH=$work/bin:$PATH" "$T" ethusd
	tmux split-window -d -v -t main:tiles env "PATH=$work/bin:$PATH" "$T" solusd
	groups=$(tmux list-panes -t main:tiles -F '#{pane_pid}')
	panes=$(tmux list-panes -t main:tiles -F '#{pane_id}')
	sleep 4 # let every tile start its feeds and stream for a bit

	case $2 in
	close) tmux kill-window -t main:tiles ;;
	q) for p in $panes; do tmux send-keys -t "$p" q; done ;;
	ctrl-c) for p in $panes; do tmux send-keys -t "$p" C-c; done ;;
	esac

	# give teardown up to 6s, then see what is left of each tile's group
	left=''
	i=0
	while [ "$i" -lt 12 ]; do
		left=''
		for g in $groups; do
			pgrep -g "$g" >/dev/null 2>&1 && left="$left $g"
		done
		[ -z "$left" ] && break
		sleep 0.5
		i=$((i + 1))
	done
	tmux kill-window -t main:tiles 2>/dev/null # (q / Ctrl-C already closed it)

	if [ -n "$left" ]; then
		fail=$((fail + 1))
		printf 'FAIL - %s: tiles left processes behind (groups:%s)\n' "$1" "$left"
		for g in $left; do
			ps -o pid,ppid,stat,command -p "$(pgrep -g "$g" | paste -sd, -)" | sed 's/^/       /'
			kill -KILL -- "-$g" 2>/dev/null # only this tile's own group
		done
	else
		pass=$((pass + 1))
		printf 'ok   - %s: all 3 tiles stopped cleanly\n' "$1"
	fi
}

r=1
while [ "$r" -le "$rounds" ]; do
	round "close the window (round $r)" close
	r=$((r + 1))
done
round "press q in each tile" q
round "press Ctrl-C in each tile" ctrl-c

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
