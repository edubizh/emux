# Contributing to emux

emux is a curated tmux keybinding "distro." The **keybindings are the product**,
so the bar is: changes are deliberate, tested in a live tmux session, and never
break someone's muscle memory by accident. These rules keep it that way — and
keep the version number honest.

## Commit messages — [Conventional Commits](https://www.conventionalcommits.org)

```
<type>(<optional scope>): <summary in the imperative>
```

| Type | Use for | Version effect |
|------|---------|----------------|
| `feat` | a new binding or capability | → **minor** |
| `fix` | a bug in existing behavior | → **patch** |
| `docs` | README / docs only | none |
| `refactor` | internal change, same behavior | none |
| `chore` | tooling, meta, repo plumbing | none |
| `feat!` / `fix!` or a `BREAKING CHANGE:` footer | changes or removes an existing binding | → **minor** while 0.x (**major** after 1.0) |

Keep each commit to one logical change. Commits carry the author's name only —
no `Co-Authored-By:` or "Generated with …" trailers crediting a pair or an AI
assistant.

## Branches

- `main` is always releasable and is **protected** — no direct pushes.
- Do work on a short-lived branch named `type/short-description`, e.g.
  `feat/zoom-toggle`, `fix/cycle-single-pane`, `docs/readme-badges`.
- One branch = one focused change. Delete it after merge.

## Pull requests

- Every change reaches `main` through a PR. Open it against `main`.
- Say **what** changed and **why**; note if any existing binding changed.
- Test the change in a real tmux session before marking it ready.
- PRs are **squash-merged**, so the PR title becomes the commit — make it a
  valid Conventional Commit.

## Versioning — [SemVer](https://semver.org), and how to not spam it

The version is `MAJOR.MINOR.PATCH`, read against the **set of keybindings**.

**emux is in initial development (0.x)**, as SemVer recommends for a young
project: it started at 0.1.0, and 1.0.0 is a deliberate future decision that the
binding set is settled. Until then:

- **MINOR** (0.3.0 → 0.4.0) — a new binding/feature, **or** a binding removed,
  renamed or changed (breaks muscle memory). A breaking change is still rare and
  deliberate: mark it `feat!` / `BREAKING CHANGE:` and call it out in the
  changelog.
- **PATCH** (0.3.0 → 0.3.1) — a bug fix or docs tweak that doesn't change the
  binding set (e.g. making the clockwise cycle stuck-proof).

After 1.0.0 the usual rules apply: breaking ⇒ MAJOR, feature ⇒ MINOR, fix ⇒ PATCH.

**The anti-spam rule:** a version is **not** bumped per commit or per PR.
Merged PRs pile up under `## [Unreleased]` in [CHANGELOG.md](CHANGELOG.md). A
release is a separate, deliberate act. When you cut one, the bump level is the
**highest-impact change since the last tag** — any breaking change or `feat` ⇒
minor (while 0.x), else patch. If nothing user-facing changed, don't release.

## Cutting a release

1. Decide the new version from the `[Unreleased]` entries (rule above).
2. In `CHANGELOG.md`, move `[Unreleased]` items under a new `## [X.Y.Z] - DATE`.
3. Merge that via PR.
4. Tag it on `main`:
   ```sh
   git tag -a vX.Y.Z -m "emux vX.Y.Z"
   git push origin vX.Y.Z
   ```
5. Publish a GitHub Release whose notes are a **flat, itemized list of the
   commit subjects** since the previous tag (each a Conventional-Commit line with
   its PR number), newest work last:
   ```sh
   git log vPREV..vX.Y.Z --reverse --pretty='- %s' | grep -v '^- chore(release)'
   ```

Tags are the contract: TPM users can pin `set -g @plugin 'edubizh/emux#vX.Y.Z'`
to freeze a known-good set of bindings.
