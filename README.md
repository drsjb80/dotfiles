# dotfiles

Steve Beaty's dotfiles: shell config, editor/terminal settings, personal
scripts, and a `fix.sh` that applies the desktop/terminal preferences that
can't live in a plain config file. Targets Linux (Mint/Cinnamon), macOS, and
a Raspberry Pi running labwc/Wayland.

## Install model

There is no clone. Download the current `main` branch as a tarball into a
temporary directory and run `fix.sh` from there. It **copies** every file to
the same place under `~` (`~/.bashrc`, `~/bin/*`, `~/.vimrc`, …), never
hard-linking, then applies the settings that can't live in a plain file.

## Install or update

The same command installs on a new machine and updates an existing one:

```bash
tmp="$(mktemp -d)" &&
curl -fsSL https://github.com/drsjb80/dotfiles/archive/refs/heads/main.tar.gz |
  tar -xz -C "$tmp" &&
bash "$tmp/dotfiles-main/fix.sh"
rm -rf "$tmp"
source ~/.bashrc      # or just open a new terminal
```

Run it again whenever this repo changes. It installs only what has been
**pushed** to GitHub, so push first.

> **Your local edits are kept.** Before replacing a file that differs from the
> repo's version, `fix.sh` saves the old one under
> `~/.dotfiles-backup/<date-time>/` and says so. Compare, and move anything
> worth keeping into the repo (or into `~/.bashrc_private`, below).

To change the dotfiles, edit them in a normal clone (for example
`~/src/dotfiles`), push, then rerun the command above. Running
`bash fix.sh` from inside that clone works too.

## What `fix.sh` does

Everything in `fix.sh` is guarded and idempotent: it no-ops the settings for
tools you don't have, and re-running it is safe.

- **Dotfiles:** copies every file in the repo (except `fix.sh`, this
  README, `.gitignore`, and any `.DS_Store`) to the same path under `~`,
  backing up any it replaces that differ.
- **Git:** the large-file pre-commit hook lands in `~/.githooks/pre-commit`,
  and `git config --global core.hooksPath ~/.githooks` makes every repo use
  it (it prompts before committing any file over 64K).
- **Linux — Cinnamon / GNOME Terminal:** block cursor, Solarized Light terminal
  theme, 80×44 window, focus-follows-mouse + auto-raise, Caps Lock → Control,
  and a few `<Super>` window keybindings.
- **Linux — Nemo:** an "Open in qView" action for a selected folder or image,
  bound to Super+Alt+Q (`.local/share/nemo/actions/qview.nemo_action`,
  `.config/nemo/accels`). A running Nemo is quit first so it can't overwrite
  the accels file on exit. `qview` must be on the desktop session's `PATH`.
- **CopyQ:** Jumpcut-style setup: Shift+Alt+V pops up the 15 most recent
  clips at the mouse, and picking one pastes it. History is plain text only,
  40 clips. Options are set and commands imported (matched by name, so
  rerunning doesn't duplicate them) through the `copyq` CLI, starting CopyQ
  if needed; the commands live in `.config/copyq/dotfiles-commands.ini`.
  Skipped without `copyq` on `PATH` or without a desktop session.
- **Raspberry Pi — labwc:** focus-follows-mouse + raise-on-focus in `rc.xml`,
  Caps Lock → Control in `environment` (seeded from the system defaults, then
  patched in place).
- **macOS:** Caps Lock → Control via `hidutil` (for the current login session;
  add a LaunchAgent to make it survive reboots).
- **Firefox / Thunderbird:** copies `userChrome.css` / `TBuserChrome.css` into
  each profile's `chrome/` directory and sets a couple of related prefs.

## Notable files

| File | What it is |
|------|------------|
| `.bashrc` | interactive-shell setup; sources the two below |
| `.bash_aliases` | all shell aliases |
| `.bash_functions` | all shell functions |
| `.bash_profile` | login-shell setup |
| `.vimrc`, `.screenrc`, `.gtkrc-2.0` | editor / tool config |
| `fix.sh` | installs the files and applies desktop/terminal settings (see above) |
| `.githooks/pre-commit` | large-file git hook, installed as `~/.githooks/pre-commit` |
| `userChrome.css`, `TBuserChrome.css` | Firefox / Thunderbird chrome tweaks |
| `.config/copyq/dotfiles-commands.ini` | CopyQ commands for the Jumpcut-style popup, imported by `fix.sh` |
| `RandomSignature.ini` | copyq command for a random e-mail signature |
| `bin/` | personal scripts |
| `.brews` | Homebrew package list |
| `CLAUDE.md` | Claude Code instructions, installed as `~/CLAUDE.md` |

## Machine-local overrides

`~/.bashrc_private` is sourced by `.bashrc` if it exists and is **not** tracked
in this repo — put per-machine paths or secrets there.
