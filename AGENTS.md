# AGENTS.md — working on emux

emux is a tmux plugin: prefix-free Option-key bindings, installed via TPM.
**The keybindings are the public API. Muscle memory is the product.**

## Must-nots
- NEVER change or remove an existing binding without a deliberate, flagged
  breaking change (`feat!`) — a MINOR bump while emux is 0.x, MAJOR after 1.0.
- NEVER commit directly to `main`. Branch → PR → squash-merge only.
- Don't bump the version per change — only at a deliberate release.
- NEVER add `Co-Authored-By:` or "Generated with …" trailers (or any AI
  attribution) to commits, PRs or tags — the history is the author's alone.

## Before any change
- PR title must be a Conventional Commit (`feat` / `fix` / `docs` / `chore` / …).
- Bindings must be tested in a LIVE tmux session.
- The cycle helper has test hooks: `EMUX_PANES`, `EMUX_CUR`, `EMUX_PRINT=1`
  to verify it visits every pane and never gets stuck, without needing tmux
  (`sh tests/emux-pane-cycle.sh`).
- Keep scripts shellcheck-clean (`emux.tmux` = bash, `bin/emux-pane-cycle` = POSIX sh).

## Layout
- `emux.tmux` — TPM entry point; installs all keybindings.
- `bin/emux-pane-cycle` — clockwise pane cycle (angle-sorted; always complete);
  with `move`, clockwise pane *move* (swap + follow) for the `⌥ q` binding.
- `bin/emux-resize-wall` — move a vertical wall as a unit (a column resizes together).
- `bin/emux` — front door: `emux b3` opens the BTC / ETH / SOL window; anything
  else is passed to `bin/emux-ticker`. Test: `sh tests/emux-b3.sh` (private tmux server).

## Full rules
See [CONTRIBUTING.md](CONTRIBUTING.md) (policy) and [CHANGELOG.md](CHANGELOG.md) (history).
