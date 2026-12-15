#!/bin/sh
# tests/emux-earth.sh — checks for `emux earth` (the security window).
#
#   1. every pane, drawn offline from fixtures (tests/fixtures/earth): the
#      right readings, and nothing wider or taller than the pane, at several sizes
#   2. the store and the collector (records saved atomically; collector stops
#      when the searcher is gone)
#   3. the searcher's commands (offline; `scan` / `who` send nothing on "n")
#   4. the real window on a PRIVATE tmux server (EMUX_EARTH_TEST=1: no password,
#      collectors run as you): its titled panes in place, reused on a second
#      run, and closing it leaves no process and no temp files behind.
#
# Never touches your tmux session. Needs tmux. Run it from anywhere:
#   sh tests/emux-earth.sh
set -u

here=$(CDPATH='' cd "$(dirname "$0")/.." && pwd)
E=$here/earth
F=$here/tests/fixtures/earth
export LC_ALL=en_US.UTF-8

pass=0
fail=0
check() { # check <description> <expected> <actual>  (exact)
	if [ "$2" = "$3" ]; then
		pass=$((pass + 1))
		printf 'ok   - %s\n' "$1"
	else
		fail=$((fail + 1))
		printf 'FAIL - %s\n       want: [%s]\n       got:  [%s]\n' "$1" "$2" "$3"
	fi
}
has() { # has <description> <substring> <text>
	if printf '%s' "$3" | grep -qF -- "$2"; then
		pass=$((pass + 1))
		printf 'ok   - %s\n' "$1"
	else
		fail=$((fail + 1))
		printf 'FAIL - %s\n       want substring: [%s]\n       got:\n%s\n' "$1" "$2" "$3"
	fi
}
# widest <text> — the longest line, in characters (bash counts UTF-8 right)
widest() { printf '%s\n' "$1" | bash -c 'm=0; while IFS= read -r l; do [ ${#l} -gt $m ] && m=${#l}; done; echo $m'; }
lines() { printf '%s\n' "$1" | wc -l | tr -d ' '; }

# A few minutes of Wi-Fi signal (dBm) for the WI-FI pane's wave; the pane adds
# the fixture's -70 as the newest sample.
HIST='-62 -66 -71 -77 -70'
# draw <pane> <cols> <rows> [store-dir] — one offline frame, no color
draw() {
	EARTH_FIX=$F EARTH_ONCE=1 EARTH_NO_COLOR=1 EARTH_COLS=$2 EARTH_LINES=$3 \
		EARTH_RATE='2202009 143360' EARTH_HIST="$HIST" "$E/bin/$1" "${4:-$F}" 2>&1
}

# --- 0. bash 3.2 traps ----------------------------------------------------------
# bash 3.2 reads "$C_BAD✗" as one variable name: every variable that touches a
# non-ASCII character must be braced.
bad=$(LC_ALL=C grep -nE '\$[A-Za-z_][A-Za-z0-9_]*[^ -~[:space:]]' "$E/lib.sh" "$E"/bin/* "$E"/cmd/* || true)
check "no unbraced \$var before a non-ASCII character" '' "$bad"
nx=$(for f in "$E"/bin/* "$E"/cmd/*; do [ -x "$f" ] || echo "$f"; done)
check "every earth script is executable" '' "$nx"

# --- 1. panes, offline ------------------------------------------------------------
d=$(draw device 56 24)
has "device: the Mac and its chip"    'MacBook Air · Apple M4 · 10-core CPU · 8-core GPU' "$d"
check "device: memory size only in its card" 0 "$(printf '%s\n' "$d" | head -1 | grep -c 'GB')"
has "device: three cards"              'CPU              GPU              MEMORY' "$d"
has "device: CPU (us + sy), GPU, memory" '37%              42%              12.3 GB' "$d"
has "device: a thin line per card"     '━━━━━─────────   ━━━━━╸────────   ━━━━━━━━━━╸───' "$d"
has "device: card captions"            'load 1.80        389 MHz          of 16 GB · 77%' "$d"
has "device: a rectangle per fast core" 'FAST CORES  ██  ▅▅  ▃▃  ▁▁           2.5 GHz' "$d"
has "device: a rectangle per efficient core" 'EFFICIENT   ▂▂  ▁▁  ▁▁  ▃▃  ▁▁  ▁▁   1.0 GHz' "$d"
dn=$(draw device 40 22)
has "device: narrow pane: one row per card" 'CPU       37%  load 1.80' "$dn"
np=$(mktemp -d "${TMPDIR:-/tmp}/emux-earth-fix.XXXXXX")
cp "$F"/* "$np/" && rm -f "$np/pm"
dp=$(EARTH_FIX=$np EARTH_ONCE=1 EARTH_NO_COLOR=1 EARTH_COLS=56 EARTH_LINES=22 "$E/bin/device" "$np")
has "device: no per-core reading = empty rectangles" 'FAST CORES  ··  ··  ··  ··' "$dp"
rm -rf "$np"
dc=$(EARTH_FIX=$F EARTH_ONCE=1 EARTH_COLS=56 EARTH_LINES=24 "$E/bin/device" "$F")
has "device: a busy core is gold on its dark rectangle" '[0;38;5;220;48;5;235m██' "$dc"
has "device: a resting core is dark amber"             '[0;38;5;94;48;5;235m▁▁' "$dc"
has "device: grouped boxes, row 1"     '╭─ BATTERY ─────────────╮  ╭─ HEAT & POWER ────────╮' "$d"
has "device: battery charge + bar"     '│ 84%   ━━━━━━━━━━━━╸── │' "$d"
has "device: heat level on its scale"  '│ normal    ━━━ ━━━ ━━━ │' "$d"
has "device: time left, chip temps"    '│ 5h12m left            │  │ cpu 52°   gpu 47°     │' "$d"
has "device: health + battery temp, watts" '│ health 96%   30°C     │  │ 5.0 W                 │' "$d"
has "device: cycles, power split"      '│ 207 charge cycles     │  │ cpu 4.1   gpu 0.9     │' "$d"
has "device: grouped boxes, row 2"     '╭─ MEMORY ──────────────╮  ╭─ SYSTEM ──────────────╮' "$d"
has "device: pressure, uptime"         '│ pressure  high        │  │ uptime    5d 9h       │' "$d"
has "device: swap"                     '│ swap      1.3 GB      │' "$d"
has "device: high pressure lights 2 steps" "$(printf '\033[38;5;214m━━━━━━ \033[38;5;208m━━━━━━ \033[38;5;237m━━━━━━')" "$dc"

w=$(draw wifi 106 13)
has "wifi: name + security"            '●  Example Net   WPA2 Enterprise' "$w"
has "wifi: connected, on the right"    'WPA2 Enterprise                                                              connected' "$w"
has "wifi: the link's ends, the signal over the wave" '╭─ THIS MAC ──────────╮                 -70 dBm   signal · fair                 ╭─ ROUTER ────────────╮' "$w"
has "wifi: your address, the wave, the router's" '│ 192.168.1.23        ├──╮ ╭─╮ ╭─╮ ╭─╮ ╭─╮ ╭─╮ ╭─╮ ╭─╮ ╭─╮ ╭─╮ ╭─╮ ╭─╮ ╭─╮ ╭────┤ 192.168.1.1         │' "$w"
has "wifi: the hardware IDs either side of the wave" '│ 06:aa:bb:cc:dd:ee   │  ╰─╯ ╰─╯ ╰─╯ ╰─╯ ╰─╯ ╰─╯ ╰─╯ ╰─╯ ╰─╯ ╰─╯ ╰─╯ ╰─╯ ╰─╯    │ 00:11:22:33:44:55   │' "$w"
has "wifi: private address; noise and ratio under the wave" '╰─ private address ───╯        noise -94 dBm quiet      ratio 24 dB okay        ╰─────────────────────╯' "$w"
has "wifi: the sheet's columns"        'RADIO                      │  SPEED               │  TRAFFIC       │  SIGNAL · last 2 min' "$w"
has "wifi: band/channel/width, link rate, traffic in" '6 GHz · ch 117 · 80 MHz    │  544 Mbps · MCS 5    │  ↓ 2.0 MB/s    │' "$w"
has "wifi: standard + country, streams, traffic out, history" 'Wi-Fi 6E · 802.11ax · US   │  2 streams           │  ↑ 140 KB/s    │  █▇▆▄▆▆' "$w"
check "wifi: no frames under the link" 0 "$(printf '%s\n' "$w" | sed -n '7,$p' | grep -c '╭')"
check "wifi: fits its 13 rows" yes "$([ "$(lines "$w")" -le 13 ] && echo yes)"
for c in 40 56 58 66 80 86 90 106 111 140; do
	check "wifi: nothing cut at $c columns" 0 "$(draw wifi "$c" 30 | grep -c '…')"
done
w80=$(draw wifi 80 13)
has "wifi: narrower wave: noise and ratio without their words" '╰─ private address ───╯  noise -94 dBm   ratio 24 dB  ╰' "$w80"
has "wifi: narrower: the sheet as rows" 'SPEED     544 Mbps · MCS 5' "$w80"
d55=$(draw device 55 22)
check "device: at 55 columns nothing is cut" 0 "$(printf '%s\n' "$d55" | grep -c '…')"
has "device: at 55 the title has the GPU too" 'MacBook Air · Apple M4 · 10-core CPU · 8-core GPU' "$d55"
has "free: a free section says so" 'free' "$(draw free 32 8)"
wn=$(draw wifi 40 30)
has "wifi: narrow: signal on one row"  'SIGNAL    -70 dBm  fair' "$wn"
has "wifi: narrow: noise, ratio"       'RATIO     24 dB  okay' "$wn"
has "wifi: narrow: your hardware ID under your address" '          06:aa:bb:cc:dd:ee  private' "$wn"
wc=$(EARTH_FIX=$F EARTH_ONCE=1 EARTH_COLS=106 EARTH_LINES=13 EARTH_HIST="$HIST" "$E/bin/wifi" "$F")
has "wifi: the wave is lit as far as the signal reaches, orange when fair" "$(printf '\033[38;5;208m──╮ ╭─╮ ╭─╮ ╭─╮ ╭─\033[38;5;237m╮ ╭─╮')" "$wc"
has "wifi: fair signal = orange value" "$(printf '\033[1m\033[38;5;208m-70\033[0m')" "$wc"
has "wifi: history: a weak sample is red" "$(printf '\033[1;38;5;196m▄')" "$wc"
has "wifi: the rules between columns are dark gray" "$(printf '\033[38;5;238m│\033[0m  \033[38;5;136mSPEED')" "$wc"
nowd=$(mktemp -d "${TMPDIR:-/tmp}/emux-earth-fix.XXXXXX")
cp "$F"/* "$nowd/" && rm -f "$nowd/wdutil"
w2=$(EARTH_FIX=$nowd EARTH_ONCE=1 EARTH_NO_COLOR=1 EARTH_COLS=106 EARTH_LINES=13 EARTH_RATE='2202009 143360' "$E/bin/wifi" "$nowd")
has "wifi without root: name hidden"   'name hidden by macOS' "$w2"
has "wifi without root: signal still"  '-70 dBm   signal · fair' "$w2"
has "wifi without root: no router ID"  '│ 06:aa:bb:cc:dd:ee   │  ╰─╯ ╰─╯ ╰─╯ ╰─╯ ╰─╯ ╰─╯ ╰─╯ ╰─╯ ╰─╯ ╰─╯ ╰─╯ ╰─╯ ╰─╯    │                     │' "$w2"
sed 's/RSSI                 : -70 dBm/RSSI                 : -86 dBm/; s/Security             : WPA2 Enterprise/Security             : None/' "$F/wdutil" >"$nowd/wdutil"
w3=$(EARTH_FIX=$nowd EARTH_ONCE=1 EARTH_NO_COLOR=1 EARTH_COLS=106 EARTH_LINES=13 "$E/bin/wifi" "$nowd")
has "wifi: weak signal"                '-86 dBm   signal · weak' "$w3"
has "wifi: a small gap is poor"        'ratio 8 dB poor' "$w3"
has "wifi: open network, in words"     'open — no password, traffic is readable' "$w3"
w3c=$(EARTH_FIX=$nowd EARTH_ONCE=1 EARTH_COLS=106 EARTH_LINES=13 "$E/bin/wifi" "$nowd")
has "wifi: an open network is red"     "$(printf '\033[1;38;5;196mopen — no password')" "$w3c"
has "wifi: weak = a red wave, barely lit" "$(printf '\033[1;38;5;196m──╮\033[38;5;237m')" "$w3c"
has "wifi: a poor ratio is red"        "$(printf '\033[1;38;5;196m8 dB')" "$w3c"
rm -rf "$nowd"

s=$(draw shield 56 20)
has "shield: cards"                    'TO FIX           LOCKED           VPN' "$s"
has "shield: counts problems"          '3                6                off' "$s"
has "shield: VPN set up but off"       'needs attention  of 9 checked     1 set up' "$s"
has "shield: firewall off"             '●  FIREWALL          off   lets anyone connect in' "$s"
has "shield: FileVault on"             '●  FILEVAULT         on    disk encrypted' "$s"
has "shield: SSH listening = open"     '●  REMOTE LOGIN      on    SSH is open' "$s"
has "shield: DNS servers"              'DNS       192.168.1.1 · 1.1.1.1' "$s"
sc=$(EARTH_FIX=$F EARTH_ONCE=1 EARTH_COLS=56 EARTH_LINES=20 "$E/bin/shield" "$F")
has "shield: a problem's dot is red"   "$(printf '\033[1;38;5;196m●\033[0m  \033[38;5;136mFIREWALL')" "$sc"
has "shield: a locked one's dot is amber" "$(printf '\033[38;5;214m●\033[0m  \033[38;5;136mFILEVAULT')" "$sc"

a=$(draw surround 58 19)
has "surround: networks heard + open"  'AIR   4 networks heard · 1 open' "$a"
has "surround: yours first"            '117  6 GHz    WPA2 Ent.  hidden  ◂ you' "$a"
has "surround: open network flagged"   '6    2.4 GHz  open       Cafe Guest' "$a"
has "surround: unknown security ≠ open" '149  5 GHz    —' "$a"
has "surround: router, padded MAC"     '192.168.1.1      00:11:22:33:44:55  router' "$a"
has "surround: private MAC noted"      'a2:4f:00:00:00:19  private' "$a"
has "surround: broadcast left out"     'NETWORK   2 devices heard' "$a"
has "surround: bluetooth summary"      'BLUETOOTH   on · 2 known · 1 connected' "$a"

c=$(draw conns 66 20)
has "conns: cards"                     'LIVE                APPS                EXPOSED' "$c"
has "conns: counts"                    '5                   2                   2' "$c"
has "conns: captions"                  '1 on your network   talking out         of 3 open doors' "$c"
has "conns: app named from its .app"   'Google Chrome       142.250.72.14' "$c"
has "conns: QUIC (udp/443) marked"     '142.250.72.16                  443 quic' "$c"
has "conns: versioned binary named"    'claude              160.79.104.10' "$c"
has "conns: process title grouped"     '192.168.1.40                  8009 lan' "$c"
check "conns: loopback chatter hidden" 0 "$(printf '%s' "$c" | grep -c '127.0.0.1')"
has "conns: IPv4+IPv6 door merged"     'rapportd            51652   ●  the network' "$c"
has "conns: local-only door"           'claude              6402    ●  this Mac only' "$c"

# Nothing may spill past the pane, at any size.
for size in '40 10' '56 15' '66 36' '90 24' '30 8'; do
	cols=${size% *} rows=${size#* }
	for p in device wifi shield surround conns free; do
		out=$(draw "$p" "$cols" "$rows")
		wd=$(widest "$out") ht=$(lines "$out")
		ok=yes
		[ "$wd" -le "$cols" ] || ok="too wide ($wd)"
		[ "$ht" -le "$rows" ] || ok="too tall ($ht)"
		check "$p fits ${cols}x$rows" yes "$ok"
	done
done

# --- 2. store + collector ---------------------------------------------------------
sd=$(mktemp -d "${TMPDIR:-/tmp}/emux-earth-store.XXXXXX")
fifo=$sd.fifo
mkfifo "$fifo"
"$E/bin/store" "$sd" <"$fifo" &
spid=$!
exec 3>"$fifo"
printf '@@ demo\nline one\nline two\n@@\n@@ half\nnot finished yet\n' >&3
sleep 1
check "store: a whole record is saved" "line one
line two" "$(cat "$sd/demo" 2>/dev/null)"
check "store: half a record is not"    no "$([ -f "$sd/half" ] && echo yes || echo no)"
printf '@@ ../escape\nx\n@@\n' >&3
sleep 1
check "store: a record name can't be a path" no "$([ -e "$sd/../escape" ] && echo yes || echo no)"
exec 3>&-
wait "$spid"
check "store: cleans up when the pipe closes" gone "$([ -d "$sd" ] && echo left || echo gone)"
rm -rf "$sd" "$fifo"

"$E/bin/collect" wifi nope >/dev/null 2>&1
check "collect: rejects a bad pid" 2 "$?"
sleep 30 &
victim=$!
"$E/bin/collect" wifi "$victim" >/dev/null 2>&1 &
cpid=$!
sleep 1
kill "$victim" 2>/dev/null
wait "$victim" 2>/dev/null
i=0
while kill -0 "$cpid" 2>/dev/null && [ "$i" -lt 10 ]; do sleep 1; i=$((i + 1)); done
check "collect: stops once the searcher is gone" stopped "$(kill -0 "$cpid" 2>/dev/null && echo running || echo stopped)"
kill "$cpid" 2>/dev/null

# --- 3. commands, offline ----------------------------------------------------------
export EARTH_HOME=$E
h=$(EARTH_NO_COLOR=1 "$E/cmd/help")
has "help: lists the commands" 'who <ip>    what one device is, and its open doors' "$h"
hw=$(EARTH_NO_COLOR=1 EARTH_COLS=100 "$E/cmd/help")
has "help: wide: the hints on the right" 'what one device is, and its open doors        asks before knocking' "$hw"
hn=$(EARTH_NO_COLOR=1 EARTH_COLS=73 "$E/cmd/help")
check "help: narrow: the hints are left out" 0 "$(printf '%s\n' "$hn" | grep -c 'asks')"
check "help: narrow: fits 73 columns" yes "$([ "$(widest "$hn")" -le 73 ] && echo yes || echo "no: $(widest "$hn")")"
check "help: no tty: no error" '' "$(EARTH_NO_COLOR=1 "$E/cmd/help" 2>&1 >/dev/null </dev/null)"
pt=$(EARTH_FIX=$F EARTH_NO_COLOR=1 "$E/cmd/ports")
has "ports: exposed door first" 'tcp   7000    ControlCenter' "$pt"
has "ports: udp listeners too"  'udp   5353' "$pt"
ar=$(EARTH_STORE=$F EARTH_NO_COLOR=1 "$E/cmd/air")
has "air: every network"        '4 networks heard' "$ar"
has "air: open one, in words"   'open — no password' "$ar"
sc=$(printf 'n\n' | EARTH_FIX=$F EARTH_STORE=$F EARTH_NO_COLOR=1 "$E/cmd/scan")
has "scan: names the network"   'every address on Example Net' "$sc"
has "scan: warns on work Wi-Fi" 'school/work network' "$sc"
has "scan: 'n' sends nothing"   'nothing sent' "$sc"
wo=$(printf 'n\n' | EARTH_FIX=$F EARTH_NO_COLOR=1 "$E/cmd/who" 192.168.1.1)
has "who: knows the router"     'your router' "$wo"
has "who: 'n' sends nothing"    'nothing sent' "$wo"
unset EARTH_HOME

# --- 4. the real window, on a private tmux server ----------------------------------
work=$(mktemp -d "${TMPDIR:-/tmp}/emux-earth-test.XXXXXX")
export TMUX_TMPDIR="$work"
unset TMUX
trap 'tmux kill-server 2>/dev/null; rm -rf "$work"' EXIT
tmux -f /dev/null new-session -d -s main -x 182 -y 47
tmux set-environment -g EMUX_EARTH_TEST 1 # panes get the server's env, not ours
mkdir "$work/home"
tmux set-environment -g HOME "$work/home" # the searcher's shell must never touch your real files
sock="$work/tmux-$(id -u)/default"
sid=$(tmux display-message -p -t main '#{session_id}')
earth() { TMUX="$sock,0,${sid#\$}" "$here/bin/emux" earth; }

earth
sleep 4
win=$(tmux list-windows -t main -F '#{window_id} #{@emux-earth}' | awk '$2 == 1 { print $1 }')
check "opens a tagged earth window" 1 "$(printf '%s\n' "$win" | grep -c .)"
check "five titled panes, two of them free" '? ? DEVICE SEARCHER WI-FI' \
	"$(tmux list-panes -t "$win" -F '#{@earth-title}' | sort | paste -sd' ' -)"
# pos <title> — "left top width height right-edge bottom-edge" of that pane;
# the two free ones ("?") come leftmost first
pos() { tmux list-panes -t "$win" -F '#{@earth-title} #{pane_left} #{pane_top} #{pane_width} #{pane_height}' | awk -v t="$1" '$1 == t { print $2, $3, $4, $5, $2 + $4, $3 + $5 }' | sort -n; }
check "DEVICE sits top-left, 22 rows" '0 1 22' "$(pos DEVICE | cut -d' ' -f1,2,4)"
check "a free section under DEVICE, to the bottom" '0 24 47' "$(pos '?' | head -1 | cut -d' ' -f1,2,6)"
check "WI-FI across the top right, 13 rows" '1 13 182' "$(pos WI-FI | awk '{ print $2, $4, $5 }')"
check "WI-FI starts right of DEVICE" "$(($(pos DEVICE | awk '{ print $5 }') + 1))" "$(pos WI-FI | cut -d' ' -f1)"
check "SEARCHER under WI-FI, down to the bottom" "$(pos WI-FI | cut -d' ' -f1) 15 47" "$(pos SEARCHER | cut -d' ' -f1,2,6)" # 1 + 13 + border
check "a free column right of SEARCHER, to the edge" '15 182 47' "$(pos '?' | tail -1 | cut -d' ' -f2,5,6)"
check "the searcher has focus" SEARCHER "$(tmux display -p -t "$win" '#{@earth-title}')"
check "amber on black" 'fg=colour214,bg=colour16' "$(tmux show -wv -t "$win" window-style)"
sleep 6
dev=$(tmux list-panes -t "$win" -F '#{@earth-title} #{pane_id}' | awk '$1 == "DEVICE" { print $2 }')
has "the DEVICE pane is drawing" 'CPU' "$(tmux capture-pane -p -t "$dev")"
wpane=$(tmux list-panes -t "$win" -F '#{@earth-title} #{pane_id}' | awk '$1 == "WI-FI" { print $2 }')
has "the WI-FI pane is drawing its link" 'THIS MAC' "$(tmux capture-pane -p -t "$wpane")"
# The searcher starts at its own (narrower) width: its help fits, unwrapped.
spane=$(tmux list-panes -t "$win" -F '#{@earth-title} #{pane_id}' | awk '$1 == "SEARCHER" { print $2 }')
scap=$(tmux capture-pane -p -t "$spane")
has "the searcher shows its help" 'find every device on this network' "$scap"
check "the help is not wrapped (no hints on a narrow searcher)" 0 "$(printf '%s\n' "$scap" | grep -c 'noisy')"
store=$(tmux display -p -t "$dev" '#{pane_start_command}' | awk '{ print $NF }' | tr -d '"')
check "the store dir is private (700)" drwx------ "$(ls -ld "$store" | cut -c1-10)"

earth
check "a second run reuses the window" 1 \
	"$(tmux list-windows -t main -F '#{@emux-earth}' | grep -c 1)"

# What you type in the searcher goes to YOUR history file — never into the
# plugin folder, where a commit could publish it.
srch=$(tmux list-panes -t "$win" -F '#{@earth-title} #{pane_id}' | awk '$1 == "SEARCHER" { print $2 }')
tmux send-keys -t "$srch" 'echo earth-history-check; fc -W' Enter
sleep 2
check "searcher history goes to your own file" 1 "$(grep -c earth-history-check "$work/home/.zsh_history" 2>/dev/null)"
check "nothing is written into the plugin's zsh folder" '.zshenv .zshrc' "$(ls -A "$E/zsh" | paste -sd' ' -)"

# Closing the window stops every tile, collector and store, and removes the dir.
gate=$(tmux list-panes -t "$win" -F '#{@earth-title} #{pane_pid}' | awk '$1 == "SEARCHER" { print $2 }')
tiles=$(tmux list-panes -t "$win" -F '#{pane_pid}')
tmux kill-window -t "$win"
i=0 left=x
while [ -n "$left" ] && [ "$i" -lt 20 ]; do
	sleep 1
	i=$((i + 1))
	left=''
	for p in $tiles; do kill -0 "$p" 2>/dev/null && left="$left tile:$p"; done
	pgrep -f "earth/bin/collect [a-z]* $gate\$" >/dev/null && left="$left collect"
	pgrep -f "earth/bin/store $store\$" >/dev/null && left="$left store"
	[ -d "$store" ] && left="$left dir"
done
check "closing the window leaves nothing behind" '' "$left"

# A tab you named "earth" yourself is not ours: it neither blocks nor is reused.
tmux new-window -t main -n earth 'sleep 300'
earth
sleep 2
check "your own earth tab: a real one opens beside it" 1 \
	"$(tmux list-windows -t main -F '#{@emux-earth}' | grep -c 1)"

# --- 5. the real password path, with a fake sudo ------------------------------------
# Real `sudo -n` takes a moment before it checks your password was given, and
# `sudo -k` makes it forget. If the gate forgets too soon, the collectors are
# refused and every password-only reading (Wi-Fi name, per-core load, power)
# is missing. This fake behaves the same way.
fake=$work/fakesudo
mkdir "$fake"
cat >"$fake/sudo" <<'FAKE'
#!/bin/sh
case $1 in
-k) : >"$FAKE_SUDO/forgot"; exit 0 ;;
-p | -v) rm -f "$FAKE_SUDO/forgot"; exit 0 ;; # the password screen: accepted
-n)
	shift
	sleep 0.5 # sudo starting up
	[ -f "$FAKE_SUDO/forgot" ] && { echo 'sudo: a password is required' >&2; exit 1; }
	exec "$@"
	;;
esac
FAKE
chmod +x "$fake/sudo"
tmux kill-server 2>/dev/null
tmux -f /dev/null new-session -d -s main -x 182 -y 47
tmux set-environment -g HOME "$work/home"
tmux set-environment -g FAKE_SUDO "$fake"
tmux set-environment -gu EMUX_EARTH_TEST
sid=$(tmux display-message -p -t main '#{session_id}')
PATH="$fake:$PATH" earth # a new window takes the PATH of the command that opened it
sleep 4
win=$(tmux list-windows -t main -F '#{window_id} #{@emux-earth}' | awk '$2 == 1 { print $1 }')
gate=$(tmux list-panes -t "$win" -F '#{@earth-title} #{pane_pid}' | awk '$1 == "SEARCHER" { print $2 }')
# (count distinct collectors: one may briefly show twice while it runs a tool)
check "password path: all three collectors keep running" 'cpu slow wifi' \
	"$(pgrep -fl "earth/bin/collect [a-z]* $gate\$" | awk '{ print $(NF - 1) }' | sort -u | paste -sd' ' -)"
dev=$(tmux list-panes -t "$win" -F '#{@earth-title} #{pane_id}' | awk '$1 == "DEVICE" { print $2 }')
store=$(tmux display -p -t "$dev" '#{pane_start_command}' | awk '{ print $NF }' | tr -d '"')
check "password path: the Wi-Fi reading arrives" yes "$([ -f "$store/wdutil" ] && echo yes || echo no)"
check "password path: the password is forgotten again" yes "$([ -f "$fake/forgot" ] && echo yes || echo no)"
tmux kill-window -t "$win"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
