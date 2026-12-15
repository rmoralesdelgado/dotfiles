# Dotfiles

Personal development environment managed with [GNU Stow](https://www.gnu.org/software/stow/) and [Homebrew](https://brew.sh/).

## Quick Start

Clone the repo, then run the installer in one of the two modes described below:

```bash
git clone https://github.com/rmoralesdelgado/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh --list   # Optional: show what each mode installs

# Then run one of these:
./install.sh          # Devcontainer/VM: core CLI tools (same as --dev)
./install.sh --full   # New Mac: full restoration
```

### Installation Modes

| Mode | Command                                | Use Case                                    |
|------|----------------------------------------|---------------------------------------------|
| Dev  | `./install.sh` or `./install.sh --dev` | Devcontainer/VM: core CLI tools             |
| Full | `./install.sh --full`                  | New Mac: all tools, apps, fonts, extensions |

If a Homebrew package fails to install, the installer still links the dotfiles, then ends with a warning and exit status 1; fix the package and run `--sync`. It also warns if zsh is missing or isn't the login shell.

### For Devcontainers

Set the dotfiles repository in VS Code's user settings. Dev mode is the default so that VS Code can parse the install script (VS Code fails to parse flags in `dotfiles.installCommand`):

```json
"dotfiles.repository": "rmoralesdelgado/dotfiles",
"dotfiles.targetPath": "~/dotfiles",
"dotfiles.installCommand": "install.sh"
```

Alternatively, add to `devcontainer.json`:

```json
{ "postCreateCommand": "git clone https://github.com/rmoralesdelgado/dotfiles.git ~/dotfiles && ~/dotfiles/install.sh" }
```

### Check and Sync

The install script provides a mechanism to check if the install has drifted and another one to sync the local dotfiles to the most recent version.

```bash
./install.sh --check        # Report drift; installs nothing
./install.sh --sync         # Pull the latest repo, install missing packages, then restow
```

Each install records its mode (dev or full) in `~/.local/state/dotfiles/mode`, and both commands use the recorded mode by default.

- **`--check`:** fetches from the remote and reports whether the repo is behind, has unpushed commits or has diverged, and whether any Brewfile packages are missing. It installs nothing, and exits non-zero if it finds drift or can't check the repo. `--check MODE` compares against a different mode.
- **`--sync`:** pulls the repo, installs missing packages, then restows every package for the mode. Restowing links new files and removes links to deleted ones. It stops if tracked files have uncommitted changes, and it doesn't upgrade outdated packages or remove extra ones.

**Changing modes:** running `./install.sh --full` moves a dev machine to full. Any other change, including one through `--sync`, stops with an error.

> **Note:** machines that were set up before modes were recorded have none, yet. Run `./install.sh --sync dev` or `./install.sh --sync full` once to record it.

### Choosing an Installation Method

This dotfiles project has been implemented so that every tool is listed in a Brewfile and installed through Homebrew. The installer, and its `--check` and `--sync` mechanisms, only know about Brewfile entries, so a tool installed another way is invisible to them.

If a package's Homebrew version is outdated or broken, the following is suggested:

1. **Upgrade:** `brew update && brew upgrade <name>`. Homebrew may already have the fix.
2. **Look for a faster channel:** run `brew update` first, so that `brew search <name>` sees Homebrew's current package list. It shows variants from Homebrew's own repositories: for example, `claude-code@latest` follows the vendor's newest releases, while `claude-code` follows its stable ones. It doesn't search third-party taps that haven't been added, so also check the vendor's installation docs; vendors with their own tap say so there, as AeroSpace does with `nikitabobko/tap`. `brew info <name>` shows the version Homebrew offers, to compare with the vendor's release notes.
3. **Use the vendor's installer** only if neither fixes the problem. Leave a comment where the Brewfile entry was, saying why, so the tool can move back to Homebrew once the problem is gone.

## Structure

This repo provides the user with a standardized way of installing both packages and dotfiles (i.e., configuration files). Packages (libraries and apps) are installed via Homebrew. Configuration files (like `.zshrc`) are linked into the home directory via Stow. Which packages and dotfiles are installed depend on the installation mode chosen: dev or full.

### What Each Mode Installs

Dev is the base, and full adds to it, for both Homebrew and Stow:

- **Homebrew:** dev installs `Brewfile.dev`, the command-line tools useful in any environment. Full installs `Brewfile`, which imports `Brewfile.dev` and adds macOS apps (casks), fonts and other extras.
- **Stow:** dev stows the packages marked `dev` in the `Stowfile`; full stows every package listed there.

### Stow Packages

Dotfiles are organized into Stow packages, one per tool. Each package mirrors `$HOME`: for the `bat` package, `bat/.config/bat/config` becomes `~/.config/bat/config`, and for the `zsh` package, `zsh/.zshrc` becomes `~/.zshrc`. Each line of the `Stowfile` names a package and the mode that needs it, for example `bat dev`.

#### `.stowrc` and Folding

`.stowrc` holds the options Stow reads when it runs from the repo folder. The most important one is `--no-folding`.

By default, Stow saves links by *folding*: when a folder such as `~/.config/herdr` doesn't exist yet, Stow creates a single link for the whole folder, pointing to `herdr/.config/herdr` in the repo. If, later on, an app saves a file in `~/.config/herdr`, then the file lands in the repo as well. That includes logs, session files and even login tokens, and a careless `git add` could commit them.

With `--no-folding`, Stow creates `~/.config/herdr` as a real folder and links only the files the repo tracks, such as `config.toml`. Whatever else the app saves stays on the machine. The cost is that a file newly added to a package isn't linked until Stow runs again. `--sync` takes care of this: it pulls the repo's latest version, then restows every package.

## Shell Environment

The ZSH configuration provides a fully customized shell experience:

- **Zinit:** plugin manager with lazy loading for fast startup
- **Starship:** minimal, fast prompt with Dracula theme
- **fzf:** fuzzy finder with custom keybindings
- **fzf-tab:** tab completion powered by fzf
- **bat:** syntax-highlighted `cat`
- **Auto-completions:** generated and kept up to date for installed tools that provide their own

## Zinit

[Zinit](https://github.com/zdharma-continuum/zinit) is the ZSH plugin manager used here. It handles binary installation from GitHub Releases and lazy-loaded plugins.

### Initialization Flow

The Zinit block in `.zshrc` runs in this order:

1. **Bootstrap:** clone Zinit into `$ZINIT_HOME` if it's missing, load it, and add `$ZPFX/bin` to `PATH`.
2. **Annex:** `z-a-bin-gem-node` enables the `sbin` ice, which creates shims for binaries in `$ZPFX/bin` without modifying `PATH` directly.
3. **Binaries:** command-line tools are fetched from GitHub Releases (`from"gh-r"`), shimmed with `sbin`, and configured with `atclone` and `atload`. Most load after the prompt appears (`wait lucid`); the prompt itself loads right away, since the shell needs it immediately.
4. **Plugins:** they load together in a single deferred `for` block. The first plugin's `atinit` calls `zicompinit`, which initializes the completion system once every plugin is registered.
5. **Local completions:** later in `.zshrc`, outside the Zinit block, completions are generated for the tools listed in `~/.config/zsh/completions`. This happens before the deferred plugins of step 4 load (see [How Completions Work](#how-completions-work)).

### Syntax Reference

`zinit ice` sets **ices** (modifiers) scoped to the immediately following `zinit` command. Key ices used here:

| Ice | Purpose |
| --- | ------- |
| `from"gh-r"` | Fetch from GitHub Releases instead of cloning |
| `as"null"` | Skip sourcing/binary treatment (used when `sbin` handles the binary) |
| `sbin"<glob>"` | Shim matched binary into `$ZPFX/bin` |
| `wait` / `wait"N"` | Defer loading post-prompt; `N` adds extra seconds |
| `lucid` | Suppress status output when using `wait` |
| `atclone"<cmd>"` | Run command after cloning |
| `atpull"%atclone"` | Re-run `atclone` command on `zinit update` |
| `atinit"<cmd>"` | Run command before sourcing the plugin |
| `atload"<cmd>"` | Run command after loading |
| `src"<file>"` | Source a file after loading |
| `completions` | Install completions found in the plugin |
| `blockf` | Block `fpath` modification (used when completions are managed manually) |
| `has"<cmd>"` | Conditionally load only if command exists in `PATH` |

Ice resolution order (observed): `atclone` → `atinit` → `pick` → `src` → `atload`. `atpull` runs independently on update (no `atinit`/`src`).

### How Completions Work

#### How zsh finds completions

A completion is a file named `_<command>`, whose first line says which command it completes, such as `#compdef uv`. zsh looks for these files in the folders listed in `fpath`. Completions don't work until `compinit` runs: it scans those folders, records which function completes which command, and caches the result in `~/.zcompdump` (set by `ZINIT[ZCOMPDUMP_PATH]`) so later shells start faster. `compinit` also defines `compdef`, the function that binds a completion to a command by hand (e.g., `compdef _uv uv`). Plugins call it for completions that don't come as files.

#### Where the files come from

This setup puts completions in two folders on `fpath`:

1. **Zinit's completions folder** (`~/.local/share/zinit/completions`): Zinit links into it the completion files that plugins ship, such as everything in `zsh-users/zsh-completions`. It does the same with completions that tools fetched from GitHub Releases generate when they're installed, such as Starship's `_starship` (through `atclone`).
2. **Local completions folder** (`~/.zfunc`; set by `$LOCAL_COMPS_DIR`): this holds completions for tools installed another way, such as `uv`, which can generate a completion but don't install it where zsh looks. To standardize the way these tools create its completions,  `~/.config/zsh/completions` lists each of these tools with the command that prints the completion file. At every shell start, `update_zsh_completions` goes through that list:
   - It skips tools that aren't installed and deletes their leftover files, so the same list works in dev and full installs.
   - It regenerates a completion only when the tool's binary has changed since the last run. Change is captured by keeping a fingerprint per tool in `~/.zfunc/.fingerprints`: the binary's real path plus its modification date. The path matters because Homebrew installs each version in its own folder but keeps the files' original build dates.
   - When it regenerates anything, it deletes the `compinit` cache, so the next `compinit` picks up the change.

   `update_zsh_completions --force` regenerates every completion, whether or not its tool changed.

#### How the system starts

`compinit` is slow, so it should run only once, after every completion file is in place. Plugins, however, may call `compdef` while they load, before `compinit` has defined it. Zinit handles both with two helpers: `zicompinit` and `zicdreplay`. While it loads plugins, Zinit provides a stand-in `compdef` that only records each call. `zicompinit` then loads and runs zsh's own `compinit` with Zinit's settings, including the cache path (`ZINIT[ZCOMPDUMP_PATH]`). Finally, `zicdreplay` repeats every recorded call with the real `compdef`.

`.zshrc` runs both in the `atinit` hook of the first plugin in the plugin block (`atinit"zicompinit; zicdreplay"`). That block loads last (`wait'1'`), after `.zshrc` has generated the local completions. `atinit` runs before the first plugin loads, so the completion system is ready before the rest of the block. This order matters for `fzf-tab`, which must load after `compinit` but before plugins that wrap widgets, such as autosuggestions and syntax highlighting.

## Platform Support

The configuration is platform-aware with conditional logic for different environments:

| Feature        | macOS | Linux | Container      |
|----------------|-------|-------|----------------|
| Homebrew       | ✅    | ✅    | ✅             |
| SSH agent init | ✅    | ✅    | ❌ (forwarded) |
| Casks          | ✅    | ❌    | ❌             |

In containers (devcontainers, Codespaces, Docker), SSH agent initialization is skipped, because SSH is forwarded from the host.

## Local Overrides

This dotfiles repo provides the convenience to override certain settings with local override files. These files live outside the repo, so they are never committed or stowed, and neither file exists by default — create them as needed. Each is loaded last by the config it overrides, so its settings win over the shared ones.

- **Shell overrides** (via `~/.config/local.zsh`): `.zshrc` sources it at the very end, if it exists. Anything valid in `.zshrc` works here: aliases, environment variables, extra `PATH` entries, or redefined functions.
- **Git overrides** (via `~/.config/git/local.config`): `.gitconfig` includes it at the end through `[include] path = ~/.config/git/local.config`. It uses the same format as `.gitconfig`, so it can set a different editor, a signing key or a work email.

## Common Commands

### Stow

Run these from the repo folder so that `.stowrc` applies.

```bash
stow bat                    # Symlink a package to $HOME
stow -D bat                 # Remove symlinks for a package
stow -R bat                 # Re-stow (remove + apply), e.g. after adding a file
./install.sh --unstow       # Unstow every package in the Stowfile
```

### Completions

```bash
update_zsh_completions --force   # Regenerate every local completion
```

Completions are refreshed automatically when a shell starts; use this if one looks out of date.

### Brewfile

Run these from the repo folder. On a dev machine, use `--file=Brewfile.dev` instead.

```bash
brew bundle check --file=Brewfile --verbose --no-upgrade   # List missing packages, as --check does
brew bundle install --file=Brewfile --no-upgrade           # Install missing packages, as --sync does
brew bundle cleanup --file=Brewfile                        # List installed packages that no Brewfile names
brew bundle dump --file=-                                  # Print every installed package in Brewfile format
```

Without `--no-upgrade`, `check` also reports outdated packages and `install` upgrades them. `cleanup` removes nothing unless given `--force`. `dump --file=-` prints to the terminal, which is handy for copying an entry into a Brewfile; writing to a Brewfile instead would overwrite it with everything installed on that machine, ignoring the dev/full split.

### Git Submodules

Updating a submodule moves it to a newer commit; the repo records that commit, so stage the submodule's path and commit it.

```bash
# Update all submodules to their latest versions
git submodule update --remote
git status                                      # Updated submodules show as "new commits"
git add <path>...                               # Stage each updated submodule's path; using `git add .` would stage everything
git commit -m "Update submodules to latest versions"

# Update only a specific submodule (e.g., tpm)
git submodule update --remote tmux/.tmux/plugins/tpm
git add tmux/.tmux/plugins/tpm
git commit -m "Update tpm to latest version"
```

## Collaborate

Changes to this repository come in three forms: updating the Homebrew packages, listed in the Brewfiles, updating the dotfiles, organized in Stow packages listed in the `Stowfile`, and updating the repository itself (features and fixes). This section will focus on the first two, since they already have well-defined processes, explained below.

Additions to the packages or to the dotfiles spread on their own: once a change is committed and pushed, `./install.sh --sync` on each machine installs new Homebrew packages and links new dotfiles. This does not happen to removals, because `--sync` never uninstalls a Homebrew package or unstows a Stow package that was removed, so each removal below includes a manual step on every machine. This is to safe keep local additions (e.g., installing a specific Homebrew package for the work machine).

Notably, `--sync` stops if tracked files have uncommitted changes, so commit each change before running it.

### Adding a Homebrew Package

1. Add a line to `Brewfile.dev` if the tool is useful in any environment, or to `Brewfile` for macOS apps and extras: `brew "<name>"` for a formula, `cask "<name>"` for a cask. Do it in the right section of the file.
2. Commit and push the change.
3. Run `./install.sh --sync` on each machine to install it.

### Removing a Homebrew Package

1. Delete its line from the Brewfile.
2. Commit and push the change.
3. On each machine, run `brew uninstall <name>`, adding `--cask` for a cask.

To find installed packages that no Brewfile lists, run `brew bundle cleanup --file=Brewfile` (or `--file=Brewfile.dev` in machines with a dev install). It only lists them; with `--force`, it uninstalls all of them, including tools installed on purpose for that machine alone.

### Adding a Stow Package

1. Create the package folder, mirroring `$HOME`: `mkdir -p <tool>/.config/<tool>`.
2. Move the tool's config files into it.
3. Add a line to the `Stowfile` with the package and its mode, for example `<tool> dev`.
4. Commit and push the change.
5. Run `./install.sh --sync` on each machine to link it. Where the tool already has a config file that isn't a link, the installer moves it to a backup folder first.

### Removing a Stow Package

1. Run `stow -D <tool>` from the repo folder, so its links are removed while Stow can still see the package.
2. Delete the package folder and its `Stowfile` line.
3. Commit and push the change.
4. On each other machine, run `stow -D <tool>` before the next `--sync`. Otherwise, the pull deletes the package and its links are left pointing at nothing.

#### In Case of Emergency

If `--sync` already removed the package, `stow -D <tool>` fails because Stow can no longer find the package, and its links are left pointing at nothing. Bring the package back from Git for a moment, then unstow it:

1. Find the commit that deleted the package: `git log -- <tool>` lists it first.
2. Run `git restore --source=<commit>~1 -- <tool>` from the repo folder; `<commit>~1` is the commit just before the deletion. It copies the package's files from that commit into the working tree only, so HEAD and the index don't change.
3. Run `stow -D <tool>`, which removes exactly the links the package made, plus the empty folders Stow created for it.
4. Run `rm -rf <tool>`. The working tree matches the repo again, so `git status` is clean.

## Changelog

### 2026-12-15

- **Python:** removed pyenv and pyenv-virtualenv, now that uv manages Python versions. This also drops the `CFLAGS`/`LDFLAGS` that `.zshrc` exported for every build, and Poetry from the completions list. pipx stays, as an alternative to `uv tool`.
- **Build tools:** removed the build tools and libraries section of `Brewfile`. Three were dependencies Homebrew installs anyway; the rest were pyenv's build dependencies or leftovers from the Brewfile's first `brew bundle dump`.
- **Aliases:** moved `aliases.zsh` into `~/.config/zsh/`, next to the other shell files, instead of loose in `~/.config`, and removed the unused `pyv` alias.

### 2026-12-14

Review of the installer and README, committed as one change.

- **Layout:** one Stow package per tool (`bat/`, `starship/`, `herdr/`…), listed with its mode in a new `Stowfile`. `.stowrc` sets `--no-folding`, so `~/.config` and each tool's folder are real and apps can't write files into the repo.
- **Packages:** tmux and Herdr moved to dev; neofetch and tldr were removed. A failed Homebrew package no longer stops the install: the dotfiles are still linked and the installer exits with 1.
- **Installer:** warns when zsh is missing or isn't the login shell. `--sync` now restows every package, so new files are linked and links to deleted ones are removed. `--check` also reports unpushed commits and a diverged repo.
- **Completions:** replaced the Zinit snippets with a list of tools (`~/.config/zsh/completions`) whose completions are regenerated only when the tool's binary changes. `compinit` now runs once, from the plugin block, and its cache lives in `~/.cache/zsh/`.
- **Editor:** dropped the Windsurf container setup. `EDITOR` is set to VS Code wherever the `code` command exists.
- **README, setup:** Quick Start presents the modes as alternatives; Check and Sync is split into its parts; "Choosing an Installation Method" explains how to find a better Homebrew channel before using a vendor installer.
- **README, structure:** Structure explains how modes map to the Brewfiles and the `Stowfile`, and why folding is off. The migration notes were removed.
- **README, Zinit:** the per-tool snippets are gone; a new "How Completions Work" section explains `fpath`, `compinit` and the start-up order.
- **README, maintenance:** Local Overrides says what each file overrides. A new Collaborate section covers adding and removing packages, including recovery when a Stow package was removed too early. The Brewfile and submodule commands no longer overwrite the Brewfile or stage everything.
