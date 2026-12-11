# Zomp Agent Conventions

Cross-project conventions for Zomp engineers - git workflow, documentation style, CI, versioning, branding. The shipped file is [`home/AGENTS.md`](home/AGENTS.md). It's named `AGENTS.md` because that's the cross-tool convention all major AI coding agents (Claude Code, Antigravity, Codex, Cursor, Aider) walk up the directory tree to find.

These are one company's opinions, published because they may be useful to others setting up the same thing. Fork and adapt; nothing here needs to be agreed with.

Conventions that apply to only one stack, or only to one kind of task, live in [`home/.claude/skills/`](home/.claude/skills) instead. `home/AGENTS.md` is loaded into every session regardless of language, so putting .NET rules there charged a Rust session roughly 2,000 tokens for advice it could not use - and, worse, stated rules like "never WPF" as if they were unconditional. A skill loads on demand: only its name and one-line description sit in context until something makes it relevant.

## Setup (one command)

This repo is meant to be cloned to a stable location and **symlinked into your home directory** so every project's AI agent picks it up automatically. Updates flow with `git pull`.

### Windows (PowerShell)

```powershell
# Run from any directory. Requires Developer Mode enabled (Settings -> Privacy & Security -> For developers -> Developer Mode), OR run as admin.
git clone git@github.com:zompinc/agent-conventions.git $HOME\agent-conventions
& $HOME\agent-conventions\bootstrap.ps1
```

### macOS / Linux

```bash
git clone git@github.com:zompinc/agent-conventions.git ~/agent-conventions
~/agent-conventions/bootstrap.sh
```

No SSH key set up? Swap either clone URL for `https://github.com/zompinc/agent-conventions.git`. Everything below works the same; you only need SSH, or a credential helper, to push a change back.

That's it. Verify with `cat ~/AGENTS.md` - it should show this repo's content - and `ls ~/.claude/skills`, which should list a link per skill in this repo.

Both scripts are idempotent, so re-run them any time. They only ever create links; nothing is copied into your home directory unless symlink creation fails. Everything of value stays in this repo, so a dead machine costs you a `git clone` and one bootstrap run.

## Updating

```bash
cd ~/agent-conventions && git pull
```

Edits to linked files are live immediately, but a newly added file or skill needs a link of its own. The `post-merge` and `post-rewrite` hooks re-run the bootstrap after every pull on `master` to create it, which also refreshes a copied install (no Dev Mode on Windows).

### Automatic updates

The bootstrap sets up `scripts/update-conventions.sh` (`.ps1` on Windows) to run on its own, from two triggers:

- **Claude session start**, through a `SessionStart` hook, so the machine you are actually working on is current when it matters.
- **A daily job** - cron on macOS and Linux, a scheduled task on Windows - for machines where no Claude session starts for a while. Set `ZOMP_NO_SCHEDULE=1` before bootstrapping to skip it.

The updater is deliberately timid. It fast-forwards only, and gives up quietly if the working tree is dirty, the branch is ahead of its remote, the branch is not `master`, it already ran in the last six hours (`ZOMP_UPDATE_MAX_AGE_HOURS`), or the network is down. It never merges, never rebases, and never touches local work. After a successful pull it re-runs the bootstrap, so a newly added skill gets linked with nobody doing anything.

Force a check with `scripts/update-conventions.sh --now`. What it did is in `.git/zomp-update.log`, which sits outside the work tree and so can never be committed.

## What's in scope

- `home/` - mirrors your home directory; every file under it is symlinked to the matching path in `$HOME`, so new files need no change to the bootstrap scripts
- `home/AGENTS.md` - always-resident conventions (git, docs and prose style, versioning principle, branding), symlinked to `~/AGENTS.md`, `~/.claude/CLAUDE.md` (the only global file Claude Code reads) and `~/.gemini/config/AGENTS.md` (Antigravity)
- `home/.gitignore` - global gitignore (OS files, editor artifacts, agent scratch), set as `core.excludesfile` unless one is already in use
- `home/.claude/skills/<name>/SKILL.md` - stack- or activity-specific conventions, loaded on demand
  - `zomp-dotnet` - .NET/C# stack defaults, architecture, packaging, build quality
  - `zomp-rust` - Rust toolchain pinning, lints, versioning from git, library licensing and features, dependencies, tests
  - `zomp-new-repo` - first-commit files, pnpm, the husky pre-commit hook (templates included), shared `.vscode` files
  - `zomp-ci` - GitHub Actions runners, local `act` runs, artifact retention, build version stamping
  - `zomp-github` - PR, issue and comment writing: length, re-reading the thread, links, squash-merge
  - `zomp-jetkvm` - driving a remote machine through a JetKVM: Paste text and key quirks, Virtual Media, SSH jump host, firmware screens
  - `zomp-lan` - LAN address plan (reserved ranges by device type, DHCP pool), adding or moving a reservation on OpenWrt, randomized-MAC catches
  - `zomp-rebase` - moving every branch stacked on a rebased one (including across worktrees), resolving conflicts from both sides' intent, checking with `range-diff` before force-pushing
  - `zomp-android-adb` - driving an Android phone over adb for device tests: tapping through Settings, Bluetooth pairing without root, keeping the screen usable
  - `zomp-esp32-bench` - ESP32 bench work: side-by-side Xtensa toolchains, ESP-IDF in its container, flaky auto-reset, UART logging and why it breaks radio links, Bluetooth Classic through esp-radio
  - `zomp-machine-setup` - setting up Claude Code on a new machine: bootstrap, the SessionStart update hook, accepting cross-session messages, Remote Control, and a checklist
- `home/.gemini/config/skills.json` - bridges `home/.claude/skills` into Google Antigravity (`agy`)
- `AGENTS.md` - instructions for editing this repo, not shipped anywhere
- `bootstrap.ps1` / `bootstrap.sh` - create the symlinks, enable this repo's hooks, and wire `core.excludesfile`
- `.githooks/` and `scripts/check-private-content.sh` - keep client names and machine paths out of a public repo, and relink after a pull

Future additions worth seeding here:

- Prettier / ESLint base configs
- VSCode `settings.json` defaults

## Editing conventions

Edit the file, commit, push. Everyone picks up the change on their next `git pull`, new skills included.

This repo is public and gets edited while working inside private repos, so a pre-commit hook scans for client names, machine paths, IP addresses and session links before anything is committed. Client names go in `~/.config/zomp/private-words.txt`, which is never committed - see [`AGENTS.md`](AGENTS.md).

The hooks are plain shell in `.githooks/`, not the husky setup `zomp-new-repo` prescribes. This repo sets up a fresh machine, so its hooks must work with nothing but git installed; husky only activates after `pnpm install`, and would make Node a prerequisite of the bootstrap and the updater.

Which file: if violating the rule causes harm, it goes in `home/AGENTS.md`. Guardrails have to be in context *before* the mistake, and a skill only loads once the model already knows it needs it - which is never the case for the rule you are about to break. If the rule is something you look up while doing a task you know you are doing, it goes in that task's skill. Language-specific reference is the common case of the second, but it is the consequence of getting it wrong, not the language, that decides.

`home/AGENTS.md` is charged to every session of every language, so keep it to rules that earn that. Everything else is a skill.

Keep both terse. Agents process every byte of context.
