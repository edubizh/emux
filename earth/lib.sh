# shellcheck shell=bash
# earth/lib.sh — the look and the frame engine every emux earth pane shares.
#
# Sourced by the panes (bash 3.2+). Helpers hand results back in REPLY instead
# of through $(…), so a redraw starts no extra processes: a pane forks only for
# the system tools it actually reads.
#
# Look: amber on black. Labels are muted amber, values bright amber, headings
# bold gold, units/hints dark amber, and red is kept for problems only.
#
# Test hooks (harmless in normal use):
#   EARTH_ONCE=1         draw one frame to stdout and exit (no screen control)
#   EARTH_COLS/LINES=<n> force the pane size
#   EARTH_FIX=<dir>      read every system tool's output from <dir>/<name>
#                        instead of running it (fully offline)
#   EARTH_NO_COLOR=1     no ANSI color

# Widths below count characters, not bytes: bars and glyphs are UTF-8.
export LC_ALL=en_US.UTF-8
ESC=$'\033'

# shellcheck disable=SC2034 # the palette is used by the panes that source this
if [ "${EARTH_NO_COLOR:-}" = 1 ]; then
	C_VAL='' C_LBL='' C_HEAD='' C_DIM='' C_TRK='' C_BAD='' C_SEC='' C_BOX='' C_RST=''
else
	C_VAL=$'\033[38;5;214m'    # values: bright amber
	C_LBL=$'\033[38;5;136m'    # labels: muted amber
	C_HEAD=$'\033[1;38;5;220m' # headings: bold gold
	C_DIM=$'\033[38;5;94m'     # units, hints, rules: dark amber
	C_TRK=$'\033[38;5;237m'    # the empty part of a bar
	C_BAD=$'\033[1;38;5;196m'  # problems: red
	C_SEC=$'\033[1;38;5;136m'  # section headings: bold muted amber
	C_BOX=$'\033[38;5;238m'    # box lines: dark gray
	C_RST=$'\033[0m'
fi

SP='                                                                                                                                                                                                        '
BLOCKS='████████████████████████████████████████████████████████████████████████████████████████████████████████████████████████████████████████████████████████████████████████████████████████████████████████'
TRACKS='░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░'
HEAVY='━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
RULE='────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────'
EIGHTHS='▏▎▍▌▋▊▉'
RAMP='▁▂▃▄▅▆▇█'
NL=$'\n'
LW=10 # label column width

# --- text ----------------------------------------------------------------------

# pad <text> <width> — REPLY = <text> cut (with …) or padded to <width> chars.
pad() {
	local s=$1 w=$2
	if [ "$w" -le 0 ]; then
		REPLY=''
	elif [ "${#s}" -gt "$w" ]; then
		REPLY="${s:0:$((w - 1))}…"
	else
		REPLY=$s${SP:0:$((w - ${#s}))}
	fi
}

# lpad <text> <width> — REPLY = <text> right-aligned in <width> chars.
lpad() {
	local s=$1 w=$2
	if [ "${#s}" -ge "$w" ]; then REPLY=$s; else REPLY=${SP:0:$((w - ${#s}))}$s; fi
}

# fit <text> <width> — REPLY = <text>, cut with … only if it is too long.
fit() {
	if [ "${#1}" -gt "$2" ]; then pad "$1" "$2"; else REPLY=$1; fi
}

# --- numbers (integer math only; bash has no floats) ---------------------------

# dec1 <num> <den> — REPLY = num/den with one decimal ("11.9").
dec1() {
	local t=$(($1 * 10 / $2))
	REPLY="$((t / 10)).$((t % 10))"
}

# bytes <n> — REPLY = 512 B / 14 KB / 2.1 MB / 1.4 GB.
bytes() {
	local n=$1
	if [ "$n" -ge 1073741824 ]; then dec1 "$n" 1073741824; REPLY="$REPLY GB"
	elif [ "$n" -ge 1048576 ]; then dec1 "$n" 1048576; REPLY="$REPLY MB"
	elif [ "$n" -ge 1024 ]; then REPLY="$((n / 1024)) KB"
	else REPLY="$n B"; fi
}

# span <seconds> — REPLY = 5d 8h / 3h 12m / 12m.
span() {
	local s=$1
	if [ "$s" -ge 86400 ]; then REPLY="$((s / 86400))d $((s % 86400 / 3600))h"
	elif [ "$s" -ge 3600 ]; then REPLY="$((s / 3600))h $((s % 3600 / 60))m"
	else REPLY="$((s / 60))m"; fi
}

# int <text> — REPLY = the leading integer of <text> ("37.8" -> 37, "" -> 0).
int() {
	local s=${1%%.*}
	s=${s//[!0-9-]/}
	REPLY=${s:-0}
}

# --- drawing -------------------------------------------------------------------

# bar <percent> <width> — REPLY = an amber bar with ⅛-cell steps on a dark track.
bar() {
	local p w=$2 e full rem part='' n
	int "$1"
	p=$REPLY
	[ "$p" -lt 0 ] && p=0
	[ "$p" -gt 100 ] && p=100
	[ "$w" -lt 1 ] && w=1
	e=$((p * w * 8 / 100))
	full=$((e / 8)) rem=$((e % 8))
	[ "$rem" -gt 0 ] && part=${EIGHTHS:$((rem - 1)):1}
	n=$((w - full - ${#part}))
	REPLY="$C_VAL${BLOCKS:0:full}$part$C_TRK${TRACKS:0:n}$C_RST"
}

# meter <percent> <width> — REPLY = a thin line that fills up: amber ━ (in
# half-cell steps) on a dark ─ track. The clean, light way to show a level.
meter() {
	local p w=$2 halves full half n
	int "$1"
	p=$REPLY
	[ "$p" -lt 0 ] && p=0
	[ "$p" -gt 100 ] && p=100
	halves=$((p * w * 2 / 100))
	full=$((halves / 2)) half=$((halves % 2))
	REPLY="$C_VAL${HEAVY:0:full}"
	[ "$half" = 1 ] && REPLY="${REPLY}╸"
	n=$((w - full - half))
	REPLY="$REPLY$C_TRK${RULE:0:n}$C_RST"
}

# spark <"v1 v2 …"> <low> <high> — REPLY = one row of ▁▂▃▄▅▆▇█ (integers).
spark() {
	local lo=$2 hi=$3 v i out=''
	[ "$hi" -le "$lo" ] && hi=$((lo + 1))
	for v in $1; do
		i=$(((v - lo) * 8 / (hi - lo)))
		[ "$i" -lt 0 ] && i=0
		[ "$i" -gt 7 ] && i=7
		out=$out${RAMP:i:1}
	done
	REPLY=$out
}

# --- frame: build a whole screen, then write it in one go -----------------------
# Lines are clamped to the pane: blank "gap" lines give way first when it is
# short, and the last line has no newline, so the screen never scrolls.

f_begin() {
	FN=0
	FL=()
	FG=()
}

# f_add <line> — one line, with the 2-column left margin.
f_add() {
	FL[FN]="  $1"
	FG[FN]=0
	FN=$((FN + 1))
}

# f_gap — a blank line for air; dropped first when the pane is short.
f_gap() {
	# never two in a row, never first
	[ "$FN" -gt 0 ] && [ "${FG[FN - 1]}" != 1 ] || return 0
	FL[FN]=''
	FG[FN]=1
	FN=$((FN + 1))
}

# f_head <title> [note] — a section heading: a quiet bold label and a dim
# note (a count, a hint). No rule lines: space separates the sections.
f_head() {
	f_add "$C_SEC$1$C_RST${2:+   $C_DIM$2$C_RST}"
}

# f_row <label> <value> [note] — "LABEL     value  note".
f_row() {
	pad "$1" "$LW"
	f_add "$C_LBL$REPLY$C_VAL$2$C_RST${3:+  $C_DIM$3$C_RST}"
}

# f_cards <spec>… — up to three cards side by side, the dashboard's headline
# numbers. A spec is "label|value|unit|percent|caption|tone":
#   LABEL        (muted)
#   value unit   (the value bold gold — red when tone is "bad", dim when "dim")
#   ━━━━━╸────   (a thin fill line, when there is a percent)
#   caption      (dim)
# On a narrow pane each card becomes one "LABEL  value unit  caption" row.
f_cards() {
	local cw mw spec lab val unit pct cap tone vc l1='' l2='' l3='' l4='' m=0 c=0
	cw=$(((COLS - 3) / 3))
	[ "$cw" -gt 20 ] && cw=20
	mw=$((cw - 3))
	for spec in "$@"; do
		IFS='|' read -r lab val unit pct cap tone <<EOF
$spec
EOF
		case $tone in bad) vc=$C_BAD ;; dim) vc=$C_DIM ;; *) vc=$C_HEAD ;; esac
		if [ "$cw" -lt 14 ]; then
			f_row "$lab" "$vc$val$C_RST$C_VAL$unit" "$cap"
			continue
		fi
		pad "$lab" "$cw"
		l1="$l1$C_LBL$REPLY$C_RST"
		pad "$val$unit" "$cw"
		l2="$l2$vc$val$C_RST$C_VAL$unit${REPLY:${#val}+${#unit}}$C_RST"
		if [ -n "$pct" ]; then
			meter "$pct" "$mw"
			l3="$l3$REPLY   "
			m=1
		else
			l3="$l3${SP:0:cw}"
		fi
		fit "$cap" $((cw - 2)) # at least two spaces before the next card
		pad "$REPLY" "$cw"
		l4="$l4$C_DIM$REPLY$C_RST"
		[ -n "$cap" ] && c=1
	done
	[ "$cw" -lt 14 ] && return
	f_add "$l1"
	f_add "$l2"
	[ "$m" = 1 ] && f_add "$l3"
	[ "$c" = 1 ] && f_add "$l4"
}

# tone <level 1-3> — REPLY = the heat color for a level: 1 amber (fine),
# 2 orange (high), 3 red (critical). The heatmap colors.
tone() {
	if [ -z "$C_RST" ]; then REPLY=''; return; fi
	case $1 in
	3) REPLY=$C_BAD ;;
	2) REPLY=$'\033[38;5;208m' ;;
	*) REPLY=$C_VAL ;;
	esac
}

# scale <level 0-3> <segment width> — REPLY = a 3-step heat scale lit up to
# <level>: amber, then orange, then red; unlit steps stay dark.
scale() {
	local i s='' seg=${HEAVY:0:$2}
	for i in 1 2 3; do
		if [ "$i" -le "$1" ]; then tone "$i"; s="$s$REPLY$seg"; else s="$s$C_TRK$seg"; fi
		[ "$i" -lt 3 ] && s="$s "
	done
	REPLY="$s$C_RST"
}

# f_boxpair <title A> <title B> — two boxes side by side, from the lines in
# the arrays BA and BB (the shorter one padded). Thin rounded dark-gray edges,
# the title in the top edge. On a narrow pane the boxes stack.
f_boxpair() {
	local w in n i a ta=$1 tb=$2
	w=$(((COLS - 3 - 2) / 2))
	if [ "$w" -lt 22 ]; then # stack them, full width
		w=$((COLS - 3))
		_box "$ta" "$w" BA
		_box "$tb" "$w" BB
		return
	fi
	in=$((w - 4))
	n=${#BA[@]}
	[ "${#BB[@]}" -gt "$n" ] && n=${#BB[@]}
	_edge "$ta" "$w"
	a=$REPLY
	_edge "$tb" "$w"
	f_add "$a  $REPLY"
	for ((i = 0; i < n; i++)); do
		_cell "${BA[i]:-}" "$in"
		a=$REPLY
		_cell "${BB[i]:-}" "$in"
		f_add "${C_BOX}│$C_RST $a ${C_BOX}│$C_RST  ${C_BOX}│$C_RST $REPLY ${C_BOX}│$C_RST"
	done
	a="${C_BOX}╰${RULE:0:$((w - 2))}╯$C_RST"
	f_add "$a  $a"
}

# f_boxes <title:width>… — boxes in a row, two columns apart, from the lines in
# the arrays B1, B2, … (one per box, in order; the shorter ones padded). Same
# edges as f_boxpair. The caller picks widths that fit the pane.
f_boxes() {
	local spec k n=0 m i l w top='' bot='' line
	k=0
	for spec in "$@"; do
		k=$((k + 1))
		eval "m=\${#B${k}[@]}"
		[ "$m" -gt "$n" ] && n=$m
		w=${spec##*:}
		_edge "${spec%:*}" "$w"
		top=$top${top:+  }$REPLY
		bot="$bot${bot:+  }${C_BOX}╰${RULE:0:$((w - 2))}╯$C_RST"
	done
	f_add "$top"
	for ((i = 0; i < n; i++)); do
		line='' k=0
		for spec in "$@"; do
			k=$((k + 1))
			eval "l=\${B${k}[i]:-}"
			_cell "$l" $((${spec##*:} - 4))
			line="$line${line:+  }${C_BOX}│$C_RST $REPLY ${C_BOX}│$C_RST"
		done
		f_add "$line"
	done
	f_add "$bot"
}

_edge() { # the top edge, with the title in it
	REPLY="${C_BOX}╭─ $C_SEC$1$C_RST$C_BOX ${RULE:0:$(($2 - 5 - ${#1}))}╮$C_RST"
}
_cell() { # one line of a box, padded (by what shows) to the inside width
	plain "$1"
	if [ "${#REPLY}" -gt "$2" ]; then clip "$1" "$2"; return; fi
	REPLY="$1$C_RST${SP:0:$(($2 - ${#REPLY}))}"
}
_box() { # one box, full width: _box <title> <width> <array name>
	local i n l
	eval "n=\${#$3[@]}"
	_edge "$1" "$2"
	f_add "$REPLY"
	for ((i = 0; i < n; i++)); do
		eval "l=\${$3[i]}"
		_cell "$l" $(($2 - 4))
		f_add "${C_BOX}│$C_RST $REPLY ${C_BOX}│$C_RST"
	done
	f_add "${C_BOX}╰${RULE:0:$(($2 - 2))}╯$C_RST"
}

# dot <ok|bad|na> — REPLY = a status dot: amber when fine, red when it needs
# fixing, dim when neutral or unknown.
dot() {
	case $1 in
	ok) REPLY="${C_VAL}●$C_RST" ;;
	bad) REPLY="${C_BAD}●$C_RST" ;;
	*) REPLY="${C_DIM}●$C_RST" ;;
	esac
}

# plain <line> — REPLY = <line> without its color codes. (A plain loop: an
# extglob pattern does the same ~50x slower in bash 3.2 — 6 ms a line.)
plain() {
	local t=$1 out=''
	while [[ $t == *"$ESC"* ]]; do
		out=$out${t%%"$ESC"*}
		t=${t#*"$ESC"}
		t=${t#*m}
	done
	REPLY=$out$t
}

# trim <text> — REPLY = <text> without leading/trailing spaces.
trim() {
	local t=$1
	t=${t#"${t%%[! ]*}"}
	REPLY=${t%"${t##*[! ]}"}
}

# clip <line> <width> — REPLY = <line> cut to <width> visible characters
# (color codes kept, "…" where it was cut). Only called for lines that overflow.
clip() {
	local l=$1 max=$2 out='' n=0 rest
	while [ -n "$l" ]; do
		if [ "${l:0:1}" = "$ESC" ]; then # copy a whole color code, it takes no room
			rest=${l#*m}
			out=$out${l:0:$((${#l} - ${#rest}))}
			l=$rest
			continue
		fi
		if [ "$n" -ge $((max - 1)) ]; then
			out=${out}…
			break
		fi
		out=$out${l:0:1}
		l=${l:1}
		n=$((n + 1))
	done
	REPLY=$out$C_RST
}

# f_end — write the frame, clamped to ROWS high and COLS wide (a line that
# would run past the right edge is cut with "…", so a narrowed pane stays clean).
f_end() {
	local drop=$((FN - ROWS)) i out='' n=0
	# Too tall? Drop gaps from the bottom up.
	i=$((FN - 1))
	while [ "$drop" -gt 0 ] && [ "$i" -ge 0 ]; do
		if [ "${FG[i]}" = 1 ]; then
			FG[i]=2
			drop=$((drop - 1))
		fi
		i=$((i - 1))
	done
	local l max=$((COLS - 1))
	for ((i = 0; i < FN; i++)); do
		[ "${FG[i]}" = 2 ] && continue
		[ "$n" -ge "$ROWS" ] && break
		if [ "$n" -gt 0 ]; then out=$out$NL; fi
		l=${FL[i]}
		plain "$l"
		if [ "${#REPLY}" -gt "$max" ]; then
			clip "$l" "$max"
			l=$REPLY
		fi
		out=$out$l$C_EOL
		n=$((n + 1))
	done
	printf '%s%s%s' "$C_HOME" "$out" "$C_EOS"
}

# --- the pane's screen ----------------------------------------------------------

# size — COLS / ROWS of this pane (read once at start and after each resize).
size() {
	local s=''
	if [ -n "${EARTH_COLS:-}${EARTH_LINES:-}" ]; then
		COLS=${EARTH_COLS:-60} ROWS=${EARTH_LINES:-20}
		return
	fi
	s=$(stty size 2>/dev/null </dev/tty) || s=''
	ROWS=${s%% *} COLS=${s##* }
	case $ROWS in '' | *[!0-9]*) ROWS=20 ;; esac
	case $COLS in '' | *[!0-9]*) COLS=60 ;; esac
}

# get <name> <command…> — REPLY = the command's output. Under EARTH_FIX it is
# the file <EARTH_FIX>/<name> instead (empty if missing): nothing real runs.
get() {
	local name=$1
	shift
	if [ -n "${EARTH_FIX:-}" ]; then
		REPLY=''
		[ -f "$EARTH_FIX/$name" ] && REPLY=$(cat "$EARTH_FIX/$name")
		return 0
	fi
	REPLY=$("$@" 2>/dev/null)
}

# slurp <file> — REPLY = the file's text (no process); fails if unreadable.
slurp() {
	local l
	REPLY=''
	[ -r "$1" ] || return 1
	while IFS= read -r l || [ -n "$l" ]; do REPLY=$REPLY$l$NL; done <"$1"
}

# earth_start — take over the pane: alternate screen, no cursor, no wrapping,
# typing ignored. Everything is put back on exit. A signal only raises a flag;
# the pane's loop sees it and leaves, so teardown never runs inside a trap.
earth_start() {
	quit=0
	resized=1
	ONCE=${EARTH_ONCE:-0}
	if [ "$ONCE" = 1 ]; then
		C_HOME='' C_EOL='' C_EOS=''
		size
		return
	fi
	C_HOME=$'\033[H' C_EOL=$'\033[K' C_EOS=$'\033[J'
	trap 'quit=1' INT TERM HUP
	trap 'resized=1' WINCH
	trap earth_stop EXIT
	TICK_READ=0
	if [ -t 0 ]; then
		TICK_READ=1
		tty_saved=$(stty -g 2>/dev/null) || tty_saved=''
		stty -echo -icanon min 1 time 0 2>/dev/null
	fi
	printf '\033[?1049h\033[?25l\033[?7l'
	size
	resized=0
}

earth_stop() {
	trap '' INT TERM HUP WINCH
	[ -n "${tty_saved:-}" ] && stty "$tty_saved" 2>/dev/null
	printf '\033[?7h\033[?25h\033[?1049l'
}

# tick <seconds> — wait for the next redraw (a keypress just redraws early).
tick() {
	[ "$ONCE" = 1 ] && return 0
	if [ "$TICK_READ" = 1 ]; then
		read -r -s -n 1 -t "$1" _ 2>/dev/null || :
	else
		sleep "$1"
	fi
	if [ "$resized" = 1 ]; then
		resized=0
		size
	fi
}

# running — the pane's loop condition: one pass under EARTH_ONCE, else until quit.
running() {
	if [ "$ONCE" = 1 ]; then
		[ "${_once_done:-0}" = 0 ] || return 1
		_once_done=1
		return 0
	fi
	[ "$quit" = 0 ]
}

# --- readers shared by panes and commands ---------------------------------------

# sp_parse <system_profiler text> — nearby Wi-Fi and Bluetooth, into arrays:
#   air_n; AN name, AC channel, AB band (GHz), AW width (MHz), AS security,
#          AM Wi-Fi mode, AG "signal / noise", AY 1 = the network you are on
#   bt_n;  BN name, BC 1 = connected, BT type; bt_on connected count, bt_state
# shellcheck disable=SC2034 # the arrays are read by the caller
sp_parse() {
	local l sec=0 where='' cur=0 name='' ch='' band='' wid='' sc='' phy='' sig=''
	local re='^([0-9]+) \(([0-9.]+)GHz, ([0-9]+)MHz'
	air_n=0 bt_n=0 bt_on=0 bt_state=''
	AN=() AC=() AB=() AW=() AS=() AM=() AG=() AY=() BN=() BT=() BC=()
	while IFS= read -r l; do
		case $l in
		Wi-Fi:) sec=1; continue ;;
		Bluetooth:) _sp_flush; sec=2; where=''; continue ;;
		[A-Z]*:) _sp_flush; sec=0; continue ;;
		esac
		if [ "$sec" = 1 ]; then
			case $l in
			'          Current Network Information:') _sp_flush; where=net cur=1; continue ;;
			'          Other Local Wi-Fi Networks:') _sp_flush; where=net cur=0; continue ;;
			'        '[!\ ]*: | '          '[!\ ]*) _sp_flush; where='' ;; # next interface / field
			esac
			[ "$where" = net ] || continue
			case $l in
			'            '[!\ ]*:) _sp_flush; name=${l#            }; name=${name%:} ;;
			*'Channel: '*)
				if [[ ${l#*: } =~ $re ]]; then
					ch=${BASH_REMATCH[1]} band=${BASH_REMATCH[2]} wid=${BASH_REMATCH[3]}
					[ "$band" = 2 ] && band=2.4 # macOS writes 2.4 GHz as "2GHz"
				fi
				;;
			*'Security: '*) sc=${l#*: } ;;
			*'PHY Mode: '*) phy=${l#*: } ;;
			*'Signal / Noise: '*) sig=${l#*: } ;;
			esac
		elif [ "$sec" = 2 ]; then
			case $l in
			*'State: '*) [ "$where" = ctl ] && bt_state=${l#*: } ;;
			'      Bluetooth Controller:') where=ctl ;;
			'      Connected:') where=1 ;;
			'      Not Connected:') where=0 ;;
			'      '[!\ ]*:) where='' ;;
			'          '[!\ ]*:)
				case $where in 0 | 1)
					BN[bt_n]=${l#          } BN[bt_n]=${BN[bt_n]%:} BC[bt_n]=$where BT[bt_n]=''
					[ "$where" = 1 ] && bt_on=$((bt_on + 1))
					bt_n=$((bt_n + 1))
					;;
				esac
				;;
			*'Minor Type: '*) [ "$bt_n" -gt 0 ] && BT[bt_n - 1]=${l#*: } ;;
			esac
		fi
	done <<EOF
$1
EOF
	_sp_flush
}

# shellcheck disable=SC2034 # the arrays are read by sp_parse's caller
_sp_flush() { # keep the network read so far (sp_parse's locals)
	[ -n "$name" ] || return 0
	AN[air_n]=$name AC[air_n]=$ch AB[air_n]=$band AW[air_n]=$wid AS[air_n]=$sc
	AM[air_n]=$phy AG[air_n]=$sig AY[air_n]=$cur
	air_n=$((air_n + 1))
	name='' ch='' band='' wid='' sc='' phy='' sig=''
}

# macfix <mac> — REPLY = the MAC with every octet two digits (arp prints
# 0:1:2:a:b:c). PRIVATE=1 when it is a made-up (locally administered) one.
# shellcheck disable=SC2034 # PRIVATE is read by the caller
macfix() {
	local IFS=: o out=''
	for o in $1; do
		[ "${#o}" = 1 ] && o=0$o
		out=$out${out:+:}$o
	done
	REPLY=$out PRIVATE=0
	case ${out:1:1} in 2 | 6 | a | e | A | E) PRIVATE=1 ;; esac
}

# sec_short <security> — REPLY = short label; OPEN=1 when there is no real password
# shellcheck disable=SC2034 # OPEN is read by the caller
sec_short() {
	OPEN=0
	case $1 in
	'') REPLY='—' ;; # not reported: unknown, not open
	None) REPLY=open OPEN=1 ;;
	*WEP*) REPLY=WEP OPEN=1 ;;
	*'WPA2/WPA3'*) REPLY='WPA2/3' ;;
	*WPA3*) REPLY=WPA3 ;;
	*WPA2*) REPLY=WPA2 ;;
	*WPA*) REPLY=WPA ;;
	*) REPLY=$1 ;;
	esac
	case $1 in *Enterprise*) REPLY="$REPLY Ent." ;; esac
}
