#!/usr/bin/env bash
#
# Dotfiles Bootstrap Script
# Installs dependencies and stows dotfiles packages
#
# Usage:
#   ./install.sh          # Same as --dev (devcontainer tools may not be able to pass flags)
#   ./install.sh --dev    # Dev environment: core CLI tools via Brewfile.dev
#   ./install.sh --full   # Full Mac restore: all tools, apps, fonts via Brewfile
#   ./install.sh --check  # Report drift from the recorded mode (installs nothing)
#   ./install.sh --sync   # Update the repo and install missing packages
#   ./install.sh --unstow # Remove all symlinks
#

# Exit when a command fails (except when in a condition (if/elif), negated with !, or on the left of || or &&)
set -e

# Find dotfiles dir absolute path via script's filename. ${BASH_SOURCE[0]} is used instead of $0 because, if the script is sourced, the former still provides the path to the script, while the latter provides the path to the calling shell (note: they behave identically if executed directly)
DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$DOTFILES_DIR"

# =============================================================================
# Configuration
# =============================================================================

# Brewfile locations
BREWFILE_DEV="$DOTFILES_DIR/Brewfile.dev"   # Core CLI tools for dev environments
BREWFILE_FULL="$DOTFILES_DIR/Brewfile"      # Full Mac restoration

# Stowfile location (contains packages for each mode)
STOWFILE="$DOTFILES_DIR/Stowfile"

# File with installation mode used on this machine; kept outside the repo
MODE_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/mode"

# =============================================================================
# Output Helpers
# =============================================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

info() { echo -e "${GREEN}[INFO]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
# Errors go to stderr so that they reach the screen even when called inside $(...), which captures only stdout.
error() { echo -e "${RED}[ERROR]${NC} $1" >&2; exit 1; }

# =============================================================================
# Platform Detection
# =============================================================================

# Return the platform via stdout
detect_platform() {
    case "$OSTYPE" in
        darwin*)  echo "macos" ;;
        linux*)   echo "linux" ;;
        *)        echo "unknown" ;;
    esac
}

PLATFORM=$(detect_platform)

# =============================================================================
# Mode
# =============================================================================

# Return the validated mode via stdout (to be captured by $(...)). The argument takes precedence over the recorded mode in MODE_FILE
resolve_mode() {
    local mode="${1:-}"
    # Use the recorded mode only when no argument was passed
    if [[ -z "$mode" && -f "$MODE_FILE" ]]; then
        mode="$(cat "$MODE_FILE")"
    fi
    case "$mode" in
        # This is not screen output: the caller's $(...) captures it
        dev|full) echo "$mode" ;;
        "") error "No mode recorded for this machine. Specify one: $0 --check|--sync dev|full" ;;
        *)  error "Invalid mode: $mode (expected dev or full)" ;;
    esac
}

# Stop if a different mode is already recorded for this machine. With "allow-upgrade", moving up (dev -> full) is accepted
guard_mode() {
    local recorded
    # With no recorded mode there is nothing to compare, so leave early. The status must be 0: the callers run this as a plain command, so set -e would exit on anything else
    [[ -f "$MODE_FILE" ]] || return 0
    recorded="$(cat "$MODE_FILE")"
    [[ "$recorded" == "$1" ]] && return 0
    [[ "${2:-}" == "allow-upgrade" && "$recorded:$1" == "dev:full" ]] && return 0
    error "This machine is recorded as '$recorded'; got '$1'.\n\
  To change its mode, delete the record and re-run:\n\
  rm \"$MODE_FILE\""
}

# Remember which mode this machine uses
record_mode() {
    mkdir -p "$(dirname "$MODE_FILE")"
    echo "$1" > "$MODE_FILE"
}

# =============================================================================
# Packages
# =============================================================================

# Install Homebrew if not present
ensure_homebrew() {
    if command -v brew &>/dev/null; then
        info "Homebrew already installed"
        return 0
    fi

    # On macOS, the Homebrew installer requires admin rights. Check early to give a clear error instead of letting the installer fail cryptically
    if [[ "$PLATFORM" == "macos" ]] && ! id -Gn | grep -qw "admin"; then
        error "Homebrew requires your account to be an Administrator.\n\
  The shell installer will fail without admin rights. Instead, install\n\
  Homebrew manually using the .pkg installer, then re-run this script:\n\
  https://github.com/Homebrew/brew/releases"
    fi

    info "Installing Homebrew..."
    NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

    # Add brew to PATH for this session
    if [[ "$PLATFORM" == "macos" ]]; then
        if [[ -x "/opt/homebrew/bin/brew" ]]; then
            eval "$(/opt/homebrew/bin/brew shellenv)"
        elif [[ -x "/usr/local/bin/brew" ]]; then
            eval "$(/usr/local/bin/brew shellenv)"
        fi
    elif [[ "$PLATFORM" == "linux" ]]; then
        eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
    fi

    # Verify installation
    if ! command -v brew &>/dev/null; then
        error "Homebrew installation failed"
    fi
    info "Homebrew installed successfully"
}

# Install from a Brewfile; extra arguments are passed to brew bundle install
install_from_brewfile() {
    local brewfile="$1"
    # Keep only the filename (remove everything up to the last slash)
    local name="${brewfile##*/}"
    # Drop the path from the arguments, leaving only the extra ones in "$@"
    shift

    if [[ ! -f "$brewfile" ]]; then
        error "Brewfile not found: $brewfile"
    fi

    info "Installing packages from $name..."
    # "$@" passes each remaining argument separately; "$*" would join them into a single one
    if ! brew bundle install --file="$brewfile" "$@"; then
        warn "Some packages from $name failed to install (see above)"
        return 1
    fi
    info "Packages from $name installed successfully"
}

# Report missing packages. The status is 0 if none are missing and non-zero otherwise
check_packages() {
    local brewfile
    case "$1" in
        dev)  brewfile="$BREWFILE_DEV" ;;
        full) brewfile="$BREWFILE_FULL" ;;
    esac

    if ! command -v brew &>/dev/null; then
        warn "Missing: Homebrew"
        return 1
    fi
    # As the last command, its status becomes the status of the function
    HOMEBREW_NO_AUTO_UPDATE=1 brew bundle check --verbose --no-upgrade --file="$brewfile"
}

# =============================================================================
# Repository & Directories
# =============================================================================

# Initialize git submodules (e.g., tpm for tmux)
init_git_submodules() {
    if ! command -v git &>/dev/null; then
        warn "git not found - skipping submodule initialization"
        return 0
    fi

    info "Initializing git submodules..."
    git submodule update --init --recursive
    info "Git submodules initialized"
}

# Create required directories
create_directories() {
    info "Creating required directories..."
    # Source zshenv to get canonical directory paths (single source of truth)
    # shellcheck source=zsh/.zshenv
    source "$DOTFILES_DIR/zsh/.zshenv"
    mkdir -p "$LOCAL_BIN_DIR"
    mkdir -p "$ZINIT_DIR"
    mkdir -p "$LOCAL_COMPS_DIR"
    mkdir -p "$CONFIG_DIR"
}

# =============================================================================
# Stow
# =============================================================================

# Print the packages to stow for the given mode, one per line. Dev gets the packages marked dev; full gets every package
stowfile_packages() {
    local mode="$1" pkg pkg_mode
    # The || part also reads a last line that has no newline at the end
    while read -r pkg pkg_mode || [[ -n "$pkg" ]]; do
        # Skip blank lines and comments
        [[ -z "$pkg" || "$pkg" == \#* ]] && continue
        case "$pkg_mode" in
            dev|full) ;;
            *) error "Stowfile: '$pkg' needs the mode dev or full" ;;
        esac
        if [[ "$mode" == full || "$pkg_mode" == "$mode" ]]; then
            echo "$pkg"
        fi
    done < "$STOWFILE"
}

# Stow the packages listed in the Stowfile for a mode
stow_packages() {
    local mode="$1" pkgs pkg
    info "Stowing dotfiles packages..."
    cd "$DOTFILES_DIR"

    # Stow needs ~/.config to be a real folder, which is now enforced by --no-folding (.stowrc). If there's a symlink, it comes from the old layout, which linked the whole folder. This stops the installation script and fix it
    if [[ -L "$HOME/.config" ]]; then
        error "~/.config is a symlink. Replace it with a real folder, then run this again"
    fi

    pkgs="$(stowfile_packages "$mode")"
    for pkg in $pkgs; do
        stow_package "$pkg"
    done
}

# Stow a single package (backup first, then stow). Stow fails if the package doesn't exist
stow_package() {
    local pkg="$1"

    backup_existing "$pkg"
    info "Stowing $pkg..."
    # -R (restow) also removes links to files that were deleted from the package
    stow -v -R --target="$HOME" "$pkg"
}

# Move real files that would block Stow into a backup folder, keeping their paths
backup_existing() {
    local pkg="$1" backup_dir src rel target
    backup_dir="$HOME/.dotfiles_backup_$(date +%Y%m%d_%H%M%S)"

    # List the package's files, skipping .git and .DS_Store like Stow does. Paths start with the package name, e.g. zsh/.zshrc
    while IFS= read -r src; do
        rel="${src#"$pkg"/}"
        target="$HOME/$rel"
        # Back up only real files. -ef is true when both paths lead to the same file, i.e. the target already reaches the repo
        if [[ -e "$target" && ! -L "$target" && ! "$target" -ef "$src" ]]; then
            info "  Backing up ~/$rel to $backup_dir"
            mkdir -p "$(dirname "$backup_dir/$rel")"
            mv "$target" "$backup_dir/$rel"
        fi
    done < <(find "$pkg" \( -name .git -o -name .DS_Store \) -prune -o \( -type f -o -type l \) -print)
}

# Warn if zsh, which the shell config needs, is missing or isn't the login shell. Only warns: everything else works without zsh
check_shell() {
    if ! command -v zsh &>/dev/null; then
        warn "zsh is not installed, so the shell config won't load. Install it, then make it your login shell"
    # $SHELL holds the login shell; ${SHELL##*/} keeps only its name, e.g. bash
    elif [[ "${SHELL##*/}" != zsh ]]; then
        warn "Your login shell is ${SHELL:-unknown}, not zsh. To switch, run: chsh -s \"\$(command -v zsh)\""
    fi
}

# =============================================================================
# Commands
# =============================================================================

main() {
    local mode="$1"
    local label
    local brew_failed=false

    case "$mode" in
        dev)  label="Dev" ;;
        full) label="Full Mac Setup" ;;
    esac

    guard_mode "$mode" allow-upgrade

    # EXIT runs the warning whenever the script ends, unless the trap is cancelled first
    trap 'warn "Installation did not complete — some steps (e.g. stow) may not have run. Check the output above."' EXIT

    echo ""
    echo "=================================="
    echo "  Dotfiles Installation ($label)"
    echo "=================================="
    echo ""
    info "Detected platform: $PLATFORM"
    echo ""

    case "$mode" in
        dev)
            info "Installing dev environment dependencies..."
            ensure_homebrew
            # A failed package shouldn't block the dotfiles, so record it and carry on
            install_from_brewfile "$BREWFILE_DEV" || brew_failed=true
            ;;
        full)
            info "Installing full Mac environment..."
            if [[ "$PLATFORM" != "macos" ]]; then
                warn "Full installation is intended for macOS. Some packages may not install on Linux."
            fi
            ensure_homebrew
            install_from_brewfile "$BREWFILE_FULL" || brew_failed=true
            ;;
    esac

    create_directories
    init_git_submodules
    stow_packages "$mode"
    record_mode "$mode"

    # The work is done, so cancel the warning
    trap - EXIT
    echo ""
    check_shell
    info "Please restart your shell or run: exec zsh"
    if $brew_failed; then
        warn "$label installation finished, but some Homebrew packages failed. Fix them, then run: $0 --sync"
        # Exit non-zero so that callers such as devcontainer tools see the failure
        exit 1
    fi
    info "$label installation complete!"
    echo ""
}

# Report drift without changing the working tree or installing anything
main_check() {
    # Variables are declared separately from their assignments, which use $(...). Reason: Keep local separate from mode="$(...)". If on one line, local x="$(cmd)", local's success (it's a function) would hide a failure inside $(...) from set -e
    local mode counts ahead behind drift=0
    mode="$(resolve_mode "${1:-}")"
    info "Checking against mode: $mode"

    # if-statement runs a command and takes the branch when its status is 0
    if ! git fetch --quiet; then
        warn "Could not fetch from the remote; repo status not checked"
        drift=1
    # Count the commits only here (ahead) and only on the remote (behind), and test whether counting worked. The value remains available below because if/elif does not create a scope
    elif ! counts="$(git rev-list --left-right --count 'HEAD...@{upstream}' 2>/dev/null)"; then
        warn "Current branch has no upstream; repo status not checked"
        drift=1
    else
        read -r ahead behind <<< "$counts"
        if [[ "$ahead" -gt 0 && "$behind" -gt 0 ]]; then
            warn "Repo has diverged: $ahead unpushed and $behind unpulled commit(s). --sync can't fast-forward; merge or rebase first"
            drift=1
        elif [[ "$behind" -gt 0 ]]; then
            warn "Repo is $behind commit(s) behind; packages below are checked against the local version"
            drift=1
        elif [[ "$ahead" -gt 0 ]]; then
            warn "Repo has $ahead unpushed commit(s); run git push so other machines get them"
            drift=1
        else
            info "Repo matches the remote"
        fi
    fi

    # Right side of || runs only if the left side fails. This records the failure (drift) instead of letting set -e exit
    check_packages "$mode" || drift=1

    if [[ "$drift" -ne 0 ]]; then
        warn "Check failed. Review the output above; $0 --sync pulls the repo and installs missing packages."
        return 1
    fi
    info "Packages are in sync and the repo matches the remote"
}

# Update the repo, then install missing packages. Runs in two passes: the first pulls and restarts the script, the second installs
main_sync() {
    local mode brew_failed=false
    mode="$(resolve_mode "${1:-}")"
    guard_mode "$mode"

    # First pass only: the variable is empty until the restart below sets it
    if [[ -z "${DOTFILES_SYNC_PULLED:-}" ]]; then
        # Stop if tracked files have changes. Untracked files don't block the sync; git pull itself refuses to overwrite them (but not ignored files)
        if [[ -n "$(git status --porcelain --untracked-files=no)" ]]; then
            git status --short --untracked-files=no
            error "Tracked files have uncommitted changes. Commit or stash them first."
        fi
        info "Updating repo..."
        # --ff-only stops if the local and remote histories diverged, instead of merging them
        git pull --ff-only || error "Could not fast-forward the repo"
        init_git_submodules
        # Restart in case the pull changed this script. exec replaces this process but the variable survives because it is passed as an environment variable. This allows to skip the "first pass" section in the second pass
        DOTFILES_SYNC_PULLED=1 exec "$DOTFILES_DIR/install.sh" --sync "$mode"
    fi

    info "Syncing mode: $mode"
    # Status 0 (nothing missing) takes this branch; any other status goes to else
    if check_packages "$mode"; then
        info "No missing packages"
    else
        ensure_homebrew
        # As in main, a failed package shouldn't block the dotfiles
        case "$mode" in
            dev)  install_from_brewfile "$BREWFILE_DEV" --no-upgrade || brew_failed=true ;;
            full) install_from_brewfile "$BREWFILE_FULL" --no-upgrade || brew_failed=true ;;
        esac
    fi
    stow_packages "$mode"
    record_mode "$mode"

    if $brew_failed; then
        warn "Sync finished, but some Homebrew packages failed. Fix them, then run: $0 --sync"
        exit 1
    fi
    info "Sync complete"
}

# Unstow all packages
main_unstow() {
    info "Detected platform: $PLATFORM"
    info "Unstowing all packages..."
    cd "$DOTFILES_DIR"
    local pkgs pkg
    pkgs="$(stowfile_packages full)"
    for pkg in $pkgs; do
        stow -v --target="$HOME" -D "$pkg"
    done
    info "Unstow complete"
}

# List packages for each mode
show_list() {
    echo "Dotfiles Package List"
    echo ""
    echo "Detected platform: $PLATFORM"
    echo ""

    echo "=== Dev Mode (--dev, default) ==="
    echo "  Source: Brewfile.dev"
    echo "  Packages:"
    if [[ -f "$BREWFILE_DEV" ]]; then
        grep -E '^brew "' "$BREWFILE_DEV" | sed 's/brew "\([^"]*\)".*/    - \1/'
    else
        echo "    (Brewfile.dev not found)"
    fi
    echo ""

    echo "  Stow packages: $(stowfile_packages dev | tr '\n' ' ')"
    echo ""

    echo "=== Full Mode (--full) ==="
    echo "  Source: Brewfile (imports Brewfile.dev)"
    echo ""
    if [[ -f "$BREWFILE_FULL" ]]; then
        echo "  Formulae (brew):"
        grep -E '^brew "' "$BREWFILE_FULL" | sed 's/brew "\([^"]*\)".*/    - \1/'
        echo ""
        echo "  Casks (GUI apps):"
        grep -E '^cask "' "$BREWFILE_FULL" | sed 's/cask "\([^"]*\)".*/    - \1/'
    else
        echo "    (Brewfile not found)"
    fi
    echo ""
    echo "  Stow packages: $(stowfile_packages full | tr '\n' ' ')"
    echo ""
}

# Show help
show_help() {
    echo "Dotfiles Bootstrap Script"
    echo ""
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  (no args)      Same as --dev"
    echo "  --dev          Dev environment: Homebrew + core CLI tools (Brewfile.dev)"
    echo "  --full         Full Mac restore: all tools, apps, fonts, extensions (Brewfile)"
    echo "  --list         List packages for each installation mode"
    echo "  --check [MODE] Report missing packages and repo updates; installs nothing"
    echo "  --sync [MODE]  Update the repo, install missing packages and restow"
    echo "                 MODE is dev or full; defaults to the recorded mode"
    echo "  --unstow       Remove all symlinks (unstow every package in the Stowfile)"
    echo "  --help, -h     Show this help message"
    echo ""
    echo "Brewfiles:"
    echo "  Brewfile.dev   Core CLI tools for devcontainers/VMs"
    echo "  Brewfile       Complete Mac environment (imports Brewfile.dev)"
    echo ""
    echo "Stow:"
    echo "  Stowfile       Packages to stow for each mode"
    echo ""
}

# =============================================================================
# CLI Entry Point
# =============================================================================

case "${1:-}" in
    --help|-h) show_help    ;;
    --list)    show_list    ;;
    --dev)     main dev     ;;
    --full)    main full    ;;
    --check)   main_check "${2:-}" ;;
    --sync)    main_sync "${2:-}"  ;;
    --unstow)  main_unstow  ;;
    # Devcontainer tools may not be able to pass flags, so dev is the default.
    "")        main dev     ;;
    *)         error "Unknown option: $1 (see $0 --help)" ;;
esac
