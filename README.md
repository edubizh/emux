# emux

**🎮 video game settings — but for tmux**

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![version](https://img.shields.io/github/v/tag/edubizh/emux?label=version&sort=semver)](https://github.com/edubizh/emux/releases)
[![install: TPM](https://img.shields.io/badge/install-TPM-1f6feb.svg)](https://github.com/tmux-plugins/tpm)

Eli Dubizh's personal [tmux](https://github.com/tmux/tmux) setup, packaged as a
plugin. Fast, **prefix-free** keybindings for splitting, navigating, and resizing
panes — add it and tmux starts to feel like a tiling window manager you drive
with one hand.

Anyone is welcome to use it.

## Requirements

- tmux 3.x or newer
- **macOS Terminal / iTerm users:** turn on **"Use Option as Meta key"** in your
  terminal profile. Every binding below fires on the Option (`⌥`) key, so
  without this setting none of them work.
- **`⌥ ←` / `⌥ →` (jump by word):** macOS terminals send `⌥ ←` as `ESC b` —
  the very same bytes as `⌥ b` — so tmux can't tell "back a word" from "back a
  tab", and `⌥ ←` switches tabs. Make the arrows send their own code and emux
  turns them back into word jumps, in any shell:
  - **Terminal.app:** Settings → Profiles → Keyboard. Double-click `⌥ ←` and
    replace its text with `\033[1;3D` (press `Esc` to type the `\033`), then do
    the same for `⌥ →` with `\033[1;3C`.
  - **iTerm2** (only with the "Natural Text Editing" preset, which is what
    makes it send `ESC b`): Profiles → Keys → Key Mappings, set `⌥ ←` to
    *Send Escape Sequence* `[1;3D` and `⌥ →` to `[1;3C`.

## Install

emux is a [TPM](https://github.com/tmux-plugins/tpm) plugin. If you don't have
TPM yet, install it first (one command — see its README).

Then add emux to your `~/.tmux.conf` and press `prefix + I` to fetch it. A
minimal config looks like:

```tmux
set -g @plugin 'tmux-plugins/tpm'
set -g @plugin 'edubizh/emux'

run '~/.tmux/plugins/tpm/tpm'   # keep this line last
```

Reload tmux and every binding below is live — no extra prefix needed to use them.

## Keybindings

Everything is **prefix-free** — hold `⌥` (Option) and tap the key. No `Ctrl-b` first.

### Split panes
| Keys | Action |
|------|--------|
| `⌥ ,` | Split **stacked** (top / bottom) |
| `⌥ .` | Split **side by side** (left / right) |

New panes open in the current pane's working directory.

### Navigate panes
| Keys | Action |
|------|--------|
| `⌥ Tab` | Cycle focus **clockwise** around the screen |
| `⌥ q` | **Move** the current pane clockwise (swap + follow) — tap to walk it around the grid |
| `⌥ ⇧ q` | **Move** the current pane **counter-clockwise** |

### Tabs
| Keys | Action |
|------|--------|
| `⌥ 1` … `⌥ 9` | Jump to tab 1–9 |
| `⌥ n` / `⌥ b` | Next / back a tab (wraps around) |
| `⌥ t` | New tab, in the current pane's folder — asks for a name first (Enter keeps the automatic one) |
| `⌥ w` | Close the current tab (asks `y/n` first — it kills what's running in it) |

A tab is a tmux **window**: it fills the screen, and the bar lists them all.
emux turns that bar into a single blue row of tabs, so it costs your panes
just one line. The current tab is inverted (blue on white) so you can see
where you are, and there is no clock or hostname:

```
  1 claude  2 b3  3 zsh          (whole row blue)
 ^^^^^^^^^^
 current tab, inverted
```

Tabs count from **1** (so `⌥ 1` is the first one) and renumber when one
closes. `⌥ t` asks for the new tab's name; leave it empty and tmux names the
tab after the program running in it. Rename any tab later with `Ctrl-b ,`.
Options, in `~/.tmux.conf` before TPM's `run` line:

```tmux
set -g @emux-tabs-position 'top'   # bar at the top (default: bottom)
set -g @emux-tabs-color 'magenta'  # bar color (default: blue) — red, colour208, '#ff8800', …
set -g @emux-tabs 'off'            # keep your own bar style (the keys still work)
```

### Typing
| Keys | Action |
|------|--------|
| `⌥ ←` / `⌥ →` | Jump back / forward a **word** in your shell — never a tab switch (needs the terminal setting in [Requirements](#requirements)) |

### Resize panes
| Keys | Action |
|------|--------|
| `⌥ ;` | Resize left |
| `⌥ '` | Resize right |
| `⌥ ↑` | Resize up |
| `⌥ ↓` | Resize down |
| `⌥ ⇧ ;` | Move the whole vertical wall **left** — a column of panes resizes together (even if offset/jagged) |
| `⌥ ⇧ '` | Move the whole vertical wall **right** |
| `⌥ =` | Snap panes to an even layout (two go **side by side**) — **press again to rotate** panes through the cells |

#### Why `↑ / ↓` has no "move together" twin (and why that's a tmux law, not a gap)

A reasonable wish: make `⌥ ↑ / ↓` resize *just the active pane* and add `⌥ ⇧ ↑ / ↓`
to move the whole horizontal wall together — a perfect mirror of `;` / `'`. **tmux
can't do it**, and it's worth knowing why.

tmux always slices the screen into **two halves first**, then subdivides each half.
That first slice is a single shared wall. So in *any* 2×2, one of the two middle
walls is one shared edge and the other is two independent edges — you get "resize
separately" on **exactly one axis** and "moves together" on the other. Both axes
separate is not a layout tmux can represent.

The default grid (`⌥ =`, and the usual "split stacked, then side-by-side" flow)
slices **top/bottom first**, so:

- the **side** walls are independent → `⌥ ;` / `⌥ '` nudge one pane (separate), and
  `⌥ ⇧ ;` / `⌥ ⇧ '` sweep the whole column wall together.
- the **top/bottom** wall is the shared one → `⌥ ↑` / `⌥ ↓` already move the entire
  wall (the two top panes are pinned to the same height, so there is no separate
  edge to grab). A `⌥ ⇧ ↑ / ↓` would do exactly what `⌥ ↑ / ↓` already does, so it
  doesn't exist.

Want the opposite? Build the grid **side-by-side first** (`⌥ .`, then `⌥ ,` inside
each column) and the whole thing transposes: now `↑ / ↓` resize separately and
`; / '` move together.

## The `⌥ =` grid — tidy, then shuffle

`⌥ =` is two gestures in one key:

- **First press** snaps every pane back to an even layout — the classic "clean
  this up." Two panes land **side by side** (left/right); three or more fill the
  as-square-as-possible grid.
- **Press it again** once the layout is already even and it **rotates the panes
  through the cells**: each pane's contents slide one slot (top-left → top-right,
  wrapping around) while the layout itself stays put. Keep tapping to walk a pane
  around the screen without re-splitting.

Two panes are the one special case: tmux's own grid would stack a pair
top/bottom, so emux snaps exactly two panes to side-by-side instead. The trick
for telling "tidy" from "rotate" is that snapping an already-even layout is a
no-op, so emux uses that to tell "the layout was messy, just tidy it" apart from
"already tidy, so rotate." Handled by [`bin/emux-grid-rotate`](bin/emux-grid-rotate).

## The clockwise `⌥ Tab` — "walking the edges"

Stock tmux cycles panes by their *creation number*. In a 2×2 grid that order
jumps diagonally (TL → TR → BL → BR) and never feels like going *around* the
screen.

emux replaces it with a **position-aware** cycle that walks the edges clockwise:

```
 TL ──▶ TR
  ▲      │
  │      ▼
 BL ◀── BR
```

### How it works (and why it never gets stuck)

An earlier version walked the edges with tmux's directional moves
(`select-pane -L/-R/-U/-D`). That looks right on a clean grid but **breaks on
irregular layouts**: directional moves can form a 2-cycle, so `⌥ Tab` gets
*stuck* bouncing between two panes and never reaches the rest. (Repro: in a 2×2,
drag the top-right pane left until it overlaps the bottom-left one — the old
cycle traps itself between those two.)

The fix orders panes by the **angle of each pane's center around the window
center**, then steps to the next pane in that clockwise order, wrapping at the
end. Because that order is a full permutation of the panes, the cycle **always
visits every pane exactly once per lap and can never get stuck** — on any
layout. It also stays immune to pane renumbering and to the `⌥ =` snap. It's
handled by the helper [`bin/emux-pane-cycle`](bin/emux-pane-cycle).

## Live crypto scanner — `emux-ticker`

emux's **finance template**: a standalone helper that turns one pane into a live
scanner tile for a crypto asset. Split panes and run it again to watch several at
once — tmux becomes a trading desk you drive one-handed.

```sh
emux-ticker btcusd        # Bitcoin
emux-ticker ethusd 10     # Ethereum, refresh 24h stats every 10s
```

Each tile shows a figlet banner (green up / red down), the live price, the
24h % change, a **24h range bar** marking where price sits between the day's low
and high, the **bid/ask spread**, 24h volume, and a body that **toggles between a
price chart and a live order book** — tap `Tab` or `Space`:

```
 ____ _____ ____                      ____ _____ ____
| __ )_   _/ ___|                    | __ )_   _/ ___|
|  _ \ | || |                        |  _ \ | || |
| |_) || || |___                     | |_) || || |___
|____/ |_| \____|                    |____/ |_| \____|

  $68,247.99   ▼ -4.35% 24h            $68,247.99   ▼ -4.35% 24h
  $67,777.00 ├─●────────┤ $71,433.73   $67,777.00 ├─●────────┤ $71,433.73
  Vol  $27.82M · spread 0.1 bps        Vol  $27.82M · spread 0.1 bps
         ▁▂   ▂▃▅▃      ▁▇             68398.00  2.500 ███████████████
   ▂▃▅▆▇▇██▅▃▂████▅▃▂▁▂▅███            68395.93  0.211 ████▍
  median · 3/3 live · [tab] book       68385.42  0.194 ████
                                       spread 0.01 (0.0 bps)
      chart view                       68385.41  0.016 ▍
                                       68372.00  2.500 ███████████████
                                       median · 3/3 live · [tab] chart
                                            order book view
```

`c` jumps to the chart, `o` to the book, `q` quits. The order book (bids green,
asks red, with depth bars) streams from Gemini only while it's on screen.

**Reflows to any pane.** The tile reads its pane size and adapts: the chart grows
into a filled area chart on tall panes and shrinks to a one-row sparkline on
short ones, and the banner / stats / body drop in priority order so nothing ever
scrolls off the top or wraps. Resize the pane and it repaints instantly.

**Why the price is trustworthy.** It streams from **three exchange websockets at
once** — Gemini, Coinbase and Kraken — and shows the **median of whichever are
live**. If one vendor stalls or drops it falls out of the median and the health
line updates (`2/3 live`); when it recovers, `3/3`. The 24h stats and order book
come from Gemini's REST API. Everything is free and needs **no API keys**.

Choose specific sources with `EMUX_VENDORS` (default: all three):

```sh
EMUX_VENDORS=gemini,kraken emux-ticker btcusd
```

**Requirements:** `websocat`, `jq`, `figlet` (`brew install websocat jq figlet`).
Works on any pair Gemini lists (not just USD-quoted). Crypto only for now —
stocks need licensed real-time data; prediction markets are a planned direction.

### `emux b3` — the big 3 in one window

One command opens a window with **BTC, ETH and SOL** side by side:

```
┌─────────┬─────────┐
│         │   ETH   │
│   BTC   ├─────────┤
│         │   SOL   │
└─────────┴─────────┘
```

Inside tmux it opens a new window named `b3`; run it again and it jumps back
to that window instead of opening a second set of feeds (it knows its own
window by a hidden tag, so a tab you named `b3` yourself doesn't get in the way). Outside tmux it
creates (or re-attaches) a session named `b3`. Close the window and every
tile shuts down with it.

`emux` is a small front door: `emux b3` builds the window, and anything else
goes straight to the ticker (`emux btcusd` = `emux-ticker btcusd`). Put it on
your PATH once:

```sh
ln -s ~/.tmux/plugins/emux/bin/emux ~/.local/bin/emux
```

## Security window — `emux earth`

One command opens a **third eye** for your Mac: your device, your surroundings,
and every connection between them — amber on black, with red kept for problems.

```
┌ DEVICE ──────────┬ WI-FI ────────────────────────────────────┐
│ cpu · cores · gpu│ your signal over the noise, its last      │
│ memory · heat ·  │ minutes · radio · speed · you → router    │
│ power · battery  ├ SEARCHER ───────────────────┬ ? ──────────┤
├ ? ───────────────┤ your own terminal + scan ·  │ free for now│
│ free for now     │ who <ip> · ports · air ·    │             │
│                  │ help                        │             │
└──────────────────┴─────────────────────────────┴─────────────┘
```

The window is being redesigned: the two `?` sections are free for now, and
SHIELD, CONNECTIONS and SURROUNDINGS (`earth/bin/shield|conns|surround`) are
out of it until we decide where they go. In the meantime the SEARCHER's
`ports` and `air` show your open doors and the Wi-Fi around you.

- **It asks for your password first**, and shows nothing until it is right.
  The password unlocks a few readings macOS keeps behind it (your Wi-Fi's
  name and router ID, per-core load, power). Those are read by a tiny
  read-only helper; your password is forgotten again right after. It locks
  the *window*, not the data: anyone at your unlocked Mac could still run
  the same commands themselves.
- **Local only.** Nothing is sent anywhere — no IP lookups, no speed tests.
  The panes only *listen*. Addresses are shown raw (looking up their names
  would send queries out).
- **Going looking is up to you**, in the SEARCHER: `scan` finds every device
  on your network and `who <ip>` knocks on one device's doors. Both say what
  they will do and ask first — a scan is visible to the network, and on
  school or work Wi-Fi it can break the rules. `ports` and `air` list every
  open door on your Mac and every Wi-Fi network around you.
- **Panes are ordinary tmux panes**: move and resize them with the usual emux
  keys; every pane reflows to its size.

Like `emux b3`, running it again jumps back to the window it made, and outside
tmux it opens an `earth` session. Closing the window stops everything it
started. macOS only. CPU / GPU temperatures need the free `macmon`
(`brew install macmon`); without it, HEAT shows macOS's thermal state and the
battery temperature.

## Versioning

emux follows [Semantic Versioning](https://semver.org) and is in initial
development (**0.x**). The keybindings are the public API: a **minor** bump adds
a binding or (rarely, and called out) changes one, and a **patch** is a fix or
docs change. 1.0.0 will mean the binding set is settled. Want a frozen set? Pin
a tag:

```tmux
set -g @plugin 'edubizh/emux#v0.2.0'
```

See [CHANGELOG.md](CHANGELOG.md) for what changed and when.

## Contributing

PRs welcome — read [CONTRIBUTING.md](CONTRIBUTING.md) first (commit style,
branches, releases). The golden rule: keep bindings stable — muscle memory is
the product.

## License

[MIT](LICENSE) © Eli Dubizh. Use it, fork it, make it your own.

---

> More of my keyboard and terminal configs will land here over time — this is
> the start of a tmux "distro," not the end of it.
