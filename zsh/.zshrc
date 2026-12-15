#! /usr/bin/env zsh
#### ZSHRC
#### Made by Raul Morales Delgado
#### Based mildly on https://github.com/dreamsofautonomy/zensh/blob/main/.zshrc


#### ENVIRONMENT

## GENERAL EXPORTS
# Dir vars are defined in .zshenv (single source of truth, also used by install.sh)
## END OF GENERAL EXPORTS


## ZINIT (ZSH plugin manager)

# Download Zinit if not there yet
if [ ! -d "$ZINIT_HOME" ]; then
   mkdir -p "$(dirname $ZINIT_HOME)"
   git clone https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME"
fi

# Source and load Zinit
source "${ZINIT_HOME}/zinit.zsh"

# Where zicompinit writes the completion cache. Zinit reads this from its own ZINIT table. compinit doesn't create the folder, so make sure it exists
ZINIT[ZCOMPDUMP_PATH]="$ZSH_COMPDUMP"
mkdir -p "${ZSH_COMPDUMP:h}"

# Ensure $ZPFX/bin is in PATH (zinit's binary install location)
[[ ":$PATH:" != *":$ZPFX/bin:"* ]] && export PATH="$ZPFX/bin:$PATH"

# INSTALL CORE ZINIT ANNEXES

# Annex to not modify PATH when installing binaries; uses $ZPFX
zinit light zdharma-continuum/z-a-bin-gem-node

# INSTALL APPS AND BINARIES VIA ZINIT

# IMPORTANT NOTE: On ices resolution order (from observation; not all possibilities incl)
# atclone -> atinit -> pick -> src -> atload. atpull runs individually (i.e., no atinit, no src...)
zinit ice wait lucid from"gh-r" as"null" sbin"fzf" \
    atclone"./fzf --zsh > init.zsh" \
    atpull"%atclone" \
    src"init.zsh" \
    atload"source ${CONFIG_DIR}/fzf/config.zsh"
zinit light junegunn/fzf

zinit wait"1" lucid from"gh-r" as"null" for \
  sbin"**/bat" completions \
    atclone"**/bat --completion zsh > _bat; **/bat cache --build" \
    atpull"%atclone" \
    atload"export BAT_CONFIG_DIR=${CONFIG_DIR}/bat" \
    @sharkdp/bat  # Modern version of `cat`
  # sbin"**/eza" eza-community/eza -- DARWIN BINARY NOT AVAILABLE ATM

export EZA_CONFIG_DIR="${CONFIG_DIR}/eza"  # TODO: Add to Zinit loading of eza when ready

# Load Starship software with local theme
# line 1: beginning of ice cmds: fetch from github release, sbin to add binary as shim 
# line 1 NOTE: not using as"program" because it only adds path to PATH; used sbin to avoid it
# line 2: set starship instructions right after cloning (create init.zsh, add completion)
# line 3: repeat atclone instructions in atpull (atpull happens when updating)
# line 4: use atload to export starship config file and make it available
# line 5: source init.zsh
zinit ice from"gh-r" sbin"starship" \
    atclone"./starship init zsh > init.zsh; ./starship completions zsh > _starship" \
    atpull"%atclone" \
    atload"export STARSHIP_CONFIG=${CONFIG_DIR}/starship/starship.toml" \
    src"init.zsh"
zinit light starship/starship

# Light-load zsh plugins
# Based on https://zdharma-continuum.github.io/zinit/wiki/Example-Minimal-Setup/
# zicompinit (compinit) and zicdreplay run in the first plugin's atinit, after every completion is in place. fzf-tab must load after compinit but before plugins that wrap widgets (autosuggestions, syntax highlighting)
zinit wait'1' lucid light-mode for \
    atinit"zicompinit; zicdreplay" blockf atpull'zinit creinstall -q .; zinit cclear' \
        zsh-users/zsh-completions \
    has"fzf" \
        Aloxaf/fzf-tab \
    atload"_zsh_autosuggest_start" \
        zsh-users/zsh-autosuggestions \
    zdharma-continuum/fast-syntax-highlighting

## END OF ZINIT


## Z-STYLE
# Based on https://github.com/Aloxaf/fzf-tab

# disable sort when completing `git checkout`
zstyle ':completion:*:git-checkout:*' sort false
# set descriptions format to enable group support
# NOTE: don't use escape sequences (like '%F{red}%d%f') here, fzf-tab will ignore them
zstyle ':completion:*:descriptions' format '[%d]'
# force zsh not to show completion menu, which allows fzf-tab to capture the unambiguous prefix
zstyle ':completion:*' menu no
# preview directory's content with eza when completing cd
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza -1 -a --icons --color=always $realpath 2>/dev/null || ls -la $realpath'
# custom fzf flags
# NOTE: fzf-tab does not follow FZF_DEFAULT_OPTS by default
zstyle ':fzf-tab:*' fzf-flags --bind=tab:accept
# To make fzf-tab follow FZF_DEFAULT_OPTS.
# NOTE: This may lead to unexpected behavior since some flags break this plugin. See Aloxaf/fzf-tab#455.
zstyle ':fzf-tab:*' use-fzf-default-opts yes
# switch group using `<` and `>`
zstyle ':fzf-tab:*' switch-group '<' '>'

## END OF Z-STYLE


## HISTORY
# Setup history params
HISTSIZE=9999
HISTFILE=~/.zsh_history
SAVEHIST=$HISTSIZE
HISTDUP=erase
setopt appendhistory  # Append to the history file
setopt sharehistory  # Share history across terminals
setopt hist_ignore_space  # Ignore commands that start with a space
setopt hist_ignore_all_dups  # Ignore duplicate commands
setopt hist_save_no_dups  # Don't save duplicate commands
setopt hist_ignore_dups  # Ignore duplicate entries
setopt hist_find_no_dups  # Ignore duplicate entries
setopt hist_reduce_blanks  # Remove superfluous blanks

# ZSH hook to prevent non-existent commands from being saved to history (this prevents typos like "gti" from cluttering your history)
zshaddhistory() {
    local cmd="${1%%$'\n'}"  # Remove trailing newline
    local first_word="${${(z)cmd}[1]}"  # Extract first word

    # Skip history check for certain patterns
    case "$first_word" in
        # Allow built-ins, assignments, and special commands
        *=*|builtin|command|noglob|nocorrect|-*)
            return 0
            ;;
    esac

    # Check if the command exists (as command, alias, function, or builtin)
    if ! (( $+commands[$first_word] || $+aliases[$first_word] ||
            $+functions[$first_word] || $+builtins[$first_word] )); then
        # Command doesn't exist, don't save to history
        return 1
    fi

    # Save to history
    return 0
}

## END OF HISTORY


## LOCAL DIR EXPORTS
# Add local directories with binaries to PATH and set contents as executable

local_dir_exports () {
    printf '%s' "[.zshrc][local_dir_exports] "
    local DIRS=("${HOME}/.local/bin" "${HOME}/.bin" "${HOME}/.orbstack/bin") # Add more here
    local SUCCESSES=()
    local FAILS=()
    local NOT_FOUNDS=()
    for i in $DIRS; do
        local ABS_PATH="${i}"
        if [[ -d $ABS_PATH ]]; then
            export PATH="$ABS_PATH:$PATH" && 
            chmod +x $ABS_PATH/* 2>/dev/null &&
            SUCCESSES+=${i} ||
            FAILS+=${i}
        else
            NOT_FOUNDS+=${i}
        fi;
    done;
    if (( ${#SUCCESSES} > 0 )); then
        printf '%s' "Successfully added $(printf '[%s] ' "${SUCCESSES[@]}")to PATH."
    fi
    if (( ${#FAILS} > 0 )); then
        printf '%s' "${RED} Failed to add $(printf '[%s] ' "${FAILS[@]}")to PATH.${NORMAL}"
    fi
    if (( ${#NOT_FOUNDS} > 0 )); then
        printf '%s' "${RED} $(printf '[%s] ' "${NOT_FOUNDS[@]}")not found.${NORMAL}"
    fi
    printf '%s\n' "";
}

# Run function:
local_dir_exports
# Unsetting function:
unset -f local_dir_exports

## END OF LOCAL EXPORTS

## ALIASES & SHORTCUTS
# Source file with consolidated aliases 
if [[ -f "${CONFIG_DIR}/aliases.zsh" ]]; then
    source "${CONFIG_DIR}/aliases.zsh"
fi

## END OF ALIASES & SHORTCUTS


#### END OF ENVIRONMENT



#### APPLICATIONS LOADING

## PYENV (AND PLUGINS)
# Docs pyenv: https://github.com/pyenv/pyenv
# Docs pyenv-virtualenv: https://github.com/pyenv/pyenv-virtualenv
# NOTE: The eval command adds shims to PATH and initializes pyenv
# Skip in containers (Python version is baked into the image)

if [[ -z "$REMOTE_CONTAINERS" && -z "$CODESPACES" && ! -f "/.dockerenv" ]]; then

    pyenv_init () {
        printf '%s' "[.zshrc][pyenv] "
        if command -v pyenv 1>/dev/null 2>&1; then
            eval "$(pyenv init -)" &&
            printf '%s\n' "Successfully initialized." ||
            printf '%s\n' "${RED}Failed to initialize.${NORMAL}"
        else
            printf '%s\n' "${RED}Command not found.${NORMAL}"
        fi
    }

    # To only add shims to PATH: 'export PATH="$(pyenv root)/shims":$PATH'

    # Additional setup to ensure successful compilation when installing new Python versions via pyenv
    # Only run on macOS with Homebrew
    if [[ "$DOTFILES_PLATFORM" == "macos" ]] && command -v brew &>/dev/null; then
        export CFLAGS="-I$(brew --prefix openssl)/include"
        export LDFLAGS="-L$(brew --prefix openssl)/lib"
    fi

    # Initializing pyenv-virtualenv plugin:
    pyenv_ve_init () {
        # Function that initializes pyenv-virtualenv
        _pyenv_ve_init () {
            eval "$(pyenv virtualenv-init -)" &&
            printf '%s\n' "Successfully initialized." ||
            printf '%s\n' "${RED} Failed to initialize.${NORMAL}"
        }

        printf '%s' "[.zshrc][pyenv-virtualenv] "
        # Checking of command is in PATH:
        if [[ $(command -v pyenv-virtualenv) && \
            $(command -v pyenv-virtualenv-init) ]]; then
            # Cases 
            case $1 in
                --manual) # Case to activate manually
                    printf '%s\n' "${RED}Not initialized.${NORMAL} To initialize, run 'pyenv_ve_init --auto'.";;
                --auto) # Case to activate automatically
                    _pyenv_ve_init;;
                *) # For all other cases
                    printf '%s\n' "${RED}Argument not recognized.${NORMAL}";;
            esac
        else
            printf '%s\n' "${RED}Command not found.${NORMAL}"
        fi

        # Unsetting to not clog autocompletions:
        unset -f _pyenv_ve_init
    }

    # pyenv_init is available but not called automatically.
    # This keeps pyenv shims out of PATH by default, avoiding conflicts with uv.
    printf '%s\n' "[.zshrc][pyenv] Not initialized. To initialize, run 'pyenv_init'."

    # Initializing pyenv-virtuallenv:
    pyenv_ve_init --manual

else
    printf '%s\n' "[.zshrc][pyenv] Container detected, skipping pyenv initialization."
fi
## END OF PYENV


#### END OF APPLICATIONS



#### SHELL & PROMPT

## LOCAL COMPLETIONS
# Some tools can generate a zsh completion but don't install it where zsh looks. COMPLETIONS_FILE lists them with the command that generates each one. The files are written to LOCAL_COMPS_DIR, which is added to fpath so compinit finds them
COMPLETIONS_FILE="${CONFIG_DIR}/zsh/completions"
fpath=("$LOCAL_COMPS_DIR" $fpath)
zmodload -F zsh/stat b:zstat

# Generate the completion of each installed tool in COMPLETIONS_FILE when its binary changed since the last run (or always, with --force). Runs at every shell start
update_zsh_completions () {
    local force=0 name generator bin comp_file stamp_file fingerprint tmp
    local -a mtime updated failed
    [[ "$1" == "--force" ]] && force=1
    [[ -f "$COMPLETIONS_FILE" ]] || return 0
    mkdir -p "$LOCAL_COMPS_DIR/.fingerprints"

    while read -r name generator; do
        # Skip blank lines and comments
        [[ -z "$name" || "$name" == \#* ]] && continue
        comp_file="$LOCAL_COMPS_DIR/_$name"
        stamp_file="$LOCAL_COMPS_DIR/.fingerprints/$name"
        bin="${commands[$name]}"

        # Not installed (e.g. a full-only tool in a dev install): remove any leftover completion
        if [[ -z "$bin" ]]; then
            rm -f "$comp_file" "$stamp_file"
            continue
        fi

        # Real path of the binary plus its modification time. Homebrew installs each version in its own folder, so the path changes on upgrade even when the file keeps its build date
        zstat -A mtime +mtime -- "${bin:A}"
        fingerprint="${bin:A} ${mtime[1]}"
        if (( ! force )) && [[ -f "$comp_file" && -f "$stamp_file" && "$(<"$stamp_file")" == "$fingerprint" ]]; then
            continue
        fi

        # Write to a temporary file first, so a failed run doesn't replace a working completion
        tmp="${comp_file}.tmp"
        if eval "$generator" > "$tmp" 2>/dev/null && [[ -s "$tmp" ]]; then
            mv "$tmp" "$comp_file"
            print -r -- "$fingerprint" > "$stamp_file"
            updated+=("$name")
        else
            rm -f "$tmp"
            failed+=("$name")
        fi
    done < "$COMPLETIONS_FILE"

    # Delete the completion cache so compinit rebuilds it with the new files
    (( ${#updated} )) && rm -f "$ZSH_COMPDUMP"
    (( ${#updated} )) && print -r -- "[.zshrc][completions] Updated: ${updated[*]}"
    (( ${#failed} )) && print -r -- "[.zshrc][completions] Failed to generate: ${failed[*]}"
    return 0
}

update_zsh_completions
## END OF LOCAL COMPLETIONS


## EDITOR
# Use VS Code as the editor (e.g. for git commit messages) when its command exists: on the Mac, or VS Code's shim inside a dev container. Without it, git falls back to vi. Set before local.zsh so that file can override it (order: GIT_EDITOR, code.editor, VISUAL, EDITOR, vi)
(( $+commands[code] )) && export EDITOR="code --wait"

# To see diffs in VS Code instead of the terminal, git has VS Code built in: git difftool --tool=vscode <commit>..<commit>
## END OF EDITOR


## LOCAL OVERRIDES
# Shell override. Source machine-specific config if it exists (not tracked in git)
# NOTE: This section should stay last so that it actually overrides this file
if [[ -f "${CONFIG_DIR}/local.zsh" ]]; then
    source "${CONFIG_DIR}/local.zsh"
fi
## END OF LOCAL OVERRIDES


## KEY BINDINGS
# Bind Alt+Left/Right to navigate words
bindkey '\e[1;3D' backward-word
bindkey '\e[1;3C' forward-word

# Bind Alt+Backspace to delete word
bindkey '\e^?' backward-kill-word
## END OF KEY BINDINGS


#### END OF ZSHRC
