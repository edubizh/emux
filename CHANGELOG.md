# Changelog

All notable changes to emux are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and emux adheres to
[Semantic Versioning](https://semver.org/spec/v2.0.0.html). While emux is in
initial development (0.x), a new feature or a change to an existing binding
bumps the MINOR number and a fix bumps the PATCH number; 1.0.0 will mark the
binding set as settled.

Releases were renumbered on 2026-12-08: v1.0.0 is now v0.1.0 and v1.1.0 is now
v0.2.0 (same commits, same contents) — 1.0 had been declared too early.

## [Unreleased]

### Added
- `emux earth` — a **security window** for your Mac: your device, your
  surroundings and every connection, amber on black (red only for problems).
  DEVICE (CPU, every core, GPU, memory, heat, power, battery), WI-FI (signal,
  noise, signal-to-noise ratio, band/channel/width, Wi-Fi standard, link
  rate, live traffic, security, your address and router), SHIELD (firewall,
  stealth mode, FileVault, SIP, Gatekeeper, private Wi-Fi address, VPN,
  Remote Login / Screen / File Sharing, DNS), SURROUNDINGS (nearby Wi-Fi with
  open networks flagged, devices heard on your network, Bluetooth) and
  CONNECTIONS (every app talking out and where to; every open port and who
  can reach it). Asks for your password first; a read-only helper is the
  only thing that runs as root, and the password is forgotten right after.
  Local only: the panes only listen. A SEARCHER pane is your own shell plus
  `scan`, `who <ip>`, `ports`, `air` and `help` — the active ones ask first.
  About 5% of one core for the whole window. Covered by `tests/emux-earth.sh`.
- **Tabs**: emux turns tmux's status bar into a tab strip — one row, filled in
  blue (`@emux-tabs-color` picks another color), so it takes a single line
  from your panes. Each tmux window is a tab — the current one inverted (blue
  on white) and bold, names cut at 16 chars, no clock or hostname. `⌥ 1` … `⌥ 9` jump to a tab, `⌥ n` / `⌥ b` go to the next /
  previous one (wrapping around), `⌥ t` opens a new one in the current
  folder and asks for its name (Enter on an empty name keeps tmux's automatic
  one), and `⌥ w` closes the current one after a `y/n` prompt. The bar sits
  at the bottom; `@emux-tabs-position 'top'` moves it, and `@emux-tabs 'off'`
  keeps your own bar style.
  - Tabs now count from **1** and renumber when one closes (existing windows
    are renumbered on load), so tmux's own `Ctrl-b 0` no longer has a target.
  - `⌥ ←` / `⌥ →` stay **word jumps** and never switch tabs. macOS terminals
    send `⌥ ←` as `ESC b` — the same bytes as `⌥ b` — so it went back a tab.
    emux now takes real Alt+arrows and hands the shell the word jump (`ESC b`
    / `ESC f`), in any shell. Needs one terminal setting so the arrows send
    their own code — see the README's Requirements.

### Fixed
- `emux b3` did nothing when you already had a tab named `b3` (say, one you
  named with `⌥ t`): it took any window called `b3` for its own and just
  switched to it. It now marks the window it opens and only reuses that one,
  so your own `b3` tab — or a `b3` session emux didn't make — is left alone and
  the real BTC / ETH / SOL window opens beside it.

## [0.3.0] - 2026-12-08

### Added
- `emux b3` — one command opens the **big 3** window: BTC full-height on the
  left, ETH and SOL stacked on the right, each a live `emux-ticker` tile. Inside
  tmux it opens a `b3` window (or jumps to the existing one, so feeds never
  double up); outside tmux it creates or re-attaches a `b3` session. Powered by
  `bin/emux`, a small front door that passes anything else straight to the
  ticker (`emux btcusd`), so it can sit on your PATH as `emux`.
- `⌥ q` / `⌥ Shift q` — **move the current pane one slot clockwise /
  counter-clockwise** (swap it with the neighbouring pane and follow it): the
  "move" twin of `⌥ Tab`, using the same clockwise order. Repeated presses walk
  the pane around the grid — handy for arranging `emux-ticker` panes — and a lap
  always visits every slot, even when panes line up (e.g. a stacked column), so
  it never gets stuck swapping the same two. Powered by `bin/emux-pane-cycle`'s
  `move` mode.
- `emux-ticker` grew from a price readout into a **scanner tile**:
  - the body **toggles between a 24h price chart and a live order book** — press
    `Tab` / `Space` (or `c` for chart, `o` for book; `q` quits). The chart is a
    block-eighths area chart that fills tall panes and degrades to a one-row
    sparkline; the order book is a depth ladder (bids/asks with size bars)
    streamed from Gemini's keyless `/v1/book` only while it's on screen.
  - **richer 24h stats**: a range bar showing where the price sits between the
    day's low and high, plus the bid/ask spread in basis points — from one added
    Gemini `v2/ticker` call (the headline % still comes from `pricefeed`).
  - the tile now **reflows to its pane**: it reads the live size via `stty`,
    guards autowrap, and degrades the layout by height, so a small or narrow pane
    no longer scrolls the banner off the top or wraps lines into drift.
  - prices drop the `$` prefix for non-USD-quoted pairs (e.g. `ethbtc`), so every
    Gemini pair renders correctly.

### Fixed
- `emux-ticker` no longer leaks its feeds when its pane is closed. Closing a
  pane (or its window/session) when the ticker was the pane's own command left
  the websocket feeds frozen-but-connected and the ticker itself spinning on a
  CPU core, deaf to Ctrl-C. Two causes: the dead tty's failed writes stayed in
  bash's output buffer and leaked into every `$(…)` of the teardown, so it
  chased escape codes instead of PIDs; and teardown ran inside the signal trap,
  where bash 3.2's `read -t` timeout could abort it halfway. Teardown now
  flushes that buffer to `/dev/null` first, and a signal only raises a quit flag
  so teardown runs outside the trap. Covered by `tests/emux-ticker-teardown.sh`
  (close / `q` / Ctrl-C, offline, on a private tmux server).

## [0.2.0] - 2026-11-12

### Added
- `bin/emux-ticker <PAIR>` — a live crypto price dashboard for a single pane: a
  big figlet banner of the asset (green up / red down), the price, the `24h`-labelled
  % change, and 24h volume in USD. The price is the **median of three exchange websocket feeds**
  (Gemini, Coinbase, Kraken), so it keeps working if one vendor drops — a health
  line shows how many are live (`3/3`). 24h %/volume come from Gemini REST. Free,
  no API keys. Run it in several split panes to watch multiple assets at once.
  Requires `websocat`, `jq`, `figlet`. The first piece of emux's "finance
  template" direction (crypto first; stocks and prediction markets later).
- `⌥ Shift ;` / `⌥ Shift '` — move a whole vertical wall together: the active pane
  and its stacked column companions resize as one, so a column (e.g. both right
  panes of a 2×2) moves in sync. Works even when panes are offset or the grid is
  jagged — not just a clean 2×2. Powered by `bin/emux-resize-wall`.

### Changed
- `⌥ =` now **rotates panes through the grid** on repeat presses. The first
  press snaps to an even layout — **two panes go side by side** (left/right,
  rather than tmux's default top/bottom stack), three or more fill the grid —
  and once the layout is already even, each further press slides every pane one
  cell (top-left → top-right, wrapping around) while keeping the layout, so you
  can shuffle which pane sits where without re-splitting. Powered by
  `bin/emux-grid-rotate`.

### Fixed
- `⌥ ;` (resize left) now actually works. The binding was silently dropped
  because `;` is tmux's command separator: the unescaped key ended the
  `bind-key` command early (`unknown key: M-`), so only `⌥ '` (resize right)
  ever installed. Escaping it (`M-\;`) registers the binding.

## [0.1.0] - 2026-10-22

First release.

### Added
- Prefix-free pane **splitting**: `⌥ ,` (stacked) and `⌥ .` (side by side),
  opening in the current pane's working directory.
- Prefix-free pane **resizing**: `⌥ ;` / `⌥ '` (left/right) and `⌥ ↑` / `⌥ ↓`
  (up/down), 5 cells per press.
- `⌥ =` to **snap** panes back to an even 2×2 grid.
- `⌥ Tab` to cycle panes **clockwise**, powered by `bin/emux-pane-cycle`: panes
  are ordered by the angle of their center around the window center, so the
  cycle always visits every pane once per lap and can never get stuck on
  irregular or overlapping layouts.
- Packaged as a **TPM plugin** via `emux.tmux`; the clockwise helper is bundled,
  so there is nothing to install by hand.
- Project docs: `README`, `CONTRIBUTING`, this changelog, PR template, and an
  MIT `LICENSE`.

[Unreleased]: https://github.com/edubizh/emux/compare/v0.3.0...HEAD
[0.3.0]: https://github.com/edubizh/emux/releases/tag/v0.3.0
[0.2.0]: https://github.com/edubizh/emux/releases/tag/v0.2.0
[0.1.0]: https://github.com/edubizh/emux/releases/tag/v0.1.0
