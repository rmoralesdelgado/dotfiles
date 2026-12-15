# Dotfiles to-do

The layout review was committed on 2026-12-14 (`3de451c`). Each item below says what to do, why, and when it's done, so it can be picked up cold. Work one at a time.

## 9. Rebuild Claude context: `CLAUDE.md` and skills

Absorbs review step 5b. About 45 minutes.

**Why:** the skills were written while the README was thin, so they explained the repo's own processes (Stow, installer, completions). The README now does that better, and the skills went stale by duplicating it.

**Principle:**
- **README:** how the system works and how to change it. Written for people; Claude reads it too.
- **`CLAUDE.md`:** only what Claude needs that the README doesn't give: where to look, rules that are easy to break, house style. Never re-explain README content.
- **Skills:** deep, rarely needed knowledge that doesn't belong in a README. Add one only after a real task shows `CLAUDE.md` plus the README fell short.

**Already done (2026-12-14):** deleted the `stow-dotfiles`, `zinit-setup` and `zsh-completions` skills; kept `alacritty-csi-u` with corrected facts; rewrote the old `lessons/` and moved them to the PKM system.

**Steps:**
1. Rewrite `CLAUDE.md` from scratch, around 40 lines:
   - **What this is:** two or three sentences, then a map from task to README section: install modes, check and sync (Quick Start, Check and Sync); adding or removing packages (Collaborate); Stow layout (Structure); completions (How Completions Work); overrides (Local Overrides).
   - **Rules that are easy to break:** never commit `gh/hosts.yml`; never `git add .`, stage paths; run Stow from the repo folder so `.stowrc` applies; a new package needs a `Stowfile` line; `--adopt` overwrites the repo, so `git diff` after; `stow -D` before deleting a package; new completions go in `zsh/.config/zsh/completions`; Homebrew is the only install channel.
   - **House style:** code comments are one line; verify tool behaviour against current docs; the user hand-edits files, so read before editing; test installer changes in a sandbox (fake `brew` on `PATH`, temporary `HOME`, local bare remote), never on the live machine.
   - **Remove:** the `lessons/` instruction, the Zinit-order and `creinstall` constraints, and the deleted skills.
2. Review `.claude/skills/alacritty-csi-u/SKILL.md`: the binding matches `alacritty/.config/alacritty/alacritty.toml`, and the frontmatter flags are what's wanted.
3. Test in a fresh Claude session: ask it to "add a config for tool X" and "add a completion for tool Y". Check it reads the right README sections and follows the rules. Fix gaps in `CLAUDE.md`, not by adding skills.
4. Track and commit: `git add CLAUDE.md .claude/skills/alacritty-csi-u/SKILL.md .claude/todo-postponed.md`. Stage paths, not `.claude/` (it holds `settings.local.json`).

**Done when:** `CLAUDE.md` repeats nothing from the README, has no stale references (`~/.zfunc`, `creinstall`, `lessons/`, Windsurf), and step 3 passes.

## Settled

- **11. `--check` vs `--sync`:** `--sync` applies the local checkout after pulling, which is correct because Stow's links already point at it. `--check` now also reports unpushed commits and a diverged repo.
- **8, 12, 13:** done in the completions redesign.
- **10. pyenv:** removed on 2026-12-15 (Brewfile, `.zshrc` section with its `CFLAGS`/`LDFLAGS`, alias, README, Starship). uv manages Python versions.
- **6. Build tools:** removed all nine on 2026-12-15. `glib`, `krb5` and `libssh2` are dependencies Homebrew installs anyway; the rest had no dependents (pyenv build deps and leftovers from the initial `brew bundle dump`).
- **7. `aliases.zsh`:** moved to `zsh/.config/zsh/aliases.zsh` on 2026-12-15; restowing removed the old `~/.config/aliases.zsh` link. It never folded `~/.config` because Stow folds only folders that don't exist yet, and `--no-folding` disables folding anyway.

## Postponed features

- `--check`: warn about package folders missing from the `Stowfile`.
- `--check`: list installed Homebrew packages missing from the Brewfiles, for information only.
- `--sync`: remove links to packages no longer in the `Stowfile` (scan home, `~/.config` and `~/.tmux` for links into the repo whose package isn't listed).
