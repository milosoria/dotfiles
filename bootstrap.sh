#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Get the directory where this script is located
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
DOTFILES_DIR="$SCRIPT_DIR"

log_info "Bootstrapping dotfiles from $DOTFILES_DIR..."

# Function to create symlinks
create_symlink() {
    local source="$1"
    local target="$2"

    # This repo can already live where the target belongs (it is cloned straight
    # into ~/.config), in which case linking would point a path at itself.
    if [[ "$source" == "$target" ]]; then
        log_success "Already in place: $target"
        return
    fi

    if [[ -L "$target" ]]; then
        if [[ "$(readlink "$target")" == "$source" ]]; then
            log_warning "Symlink already exists: $target"
            return
        fi
        log_warning "Replacing symlink: $target -> $(readlink "$target")"
        rm "$target"
    elif [[ -e "$target" ]]; then
        log_warning "File exists, creating backup: $target -> $target.backup"
        mv "$target" "$target.backup"
    fi

    mkdir -p "$(dirname "$target")"
    ln -s "$source" "$target"
    log_success "Created symlink: $target -> $source"
}

# Create .config directory if it doesn't exist
mkdir -p "$HOME/.config"

# Symlink configuration directories
CONFIG_DIRS=(
    "nvim"
    "rex"
    "kitty"
    "tmux"
    "zsh"
    "git"
    "gh"
    "raycast"
    "cursor"
    "zathura"
    "custom_commands"
)

for dir in "${CONFIG_DIRS[@]}"; do
    if [[ -d "$DOTFILES_DIR/$dir" ]]; then
        create_symlink "$DOTFILES_DIR/$dir" "$HOME/.config/$dir"
    else
        log_warning "Directory not found: $DOTFILES_DIR/$dir"
    fi
done

# Special handling for Cursor configuration files
CURSOR_USER_DIR="$HOME/Library/Application Support/Cursor/User"
if [[ -d "$CURSOR_USER_DIR" ]]; then
    log_info "Setting up Cursor configuration..."

    # Create symlinks for Cursor config files
    if [[ -f "$DOTFILES_DIR/cursor/settings.json" ]]; then
        create_symlink "$DOTFILES_DIR/cursor/settings.json" "$CURSOR_USER_DIR/settings.json"
    fi

    if [[ -f "$DOTFILES_DIR/cursor/keybindings.json" ]]; then
        create_symlink "$DOTFILES_DIR/cursor/keybindings.json" "$CURSOR_USER_DIR/keybindings.json"
    fi

    log_success "Cursor configuration completed"
else
    log_warning "Cursor not found. Configuration files are available in cursor/ directory."
    log_info "Install Cursor and run this script again to set up configuration."
fi

# Claude Code: the real files live in this repo, ~/.claude points at them.
# Everything else in ~/.claude is runtime state (sessions, plugins, caches) and stays local.
if [[ -d "$DOTFILES_DIR/claude" ]]; then
    log_info "Setting up Claude Code configuration..."
    mkdir -p "$HOME/.claude"

    CLAUDE_ITEMS=(
        "CLAUDE.md"
        "settings.json"
        "commands"
        "agents"
        "skills"
        "scripts"
        "themes"
        "hooks"
        "mods"
    )

    for item in "${CLAUDE_ITEMS[@]}"; do
        if [[ -e "$DOTFILES_DIR/claude/$item" ]]; then
            create_symlink "$DOTFILES_DIR/claude/$item" "$HOME/.claude/$item"
        fi
    done

    # user-scope MCP servers live in ~/.claude.json, which is not versioned
    MCP_FILE="$DOTFILES_DIR/claude/mcp-servers.json"
    if [[ -f "$MCP_FILE" ]] && command -v claude &> /dev/null && command -v jq &> /dev/null; then
        while read -r name; do
            if claude mcp get "$name" &> /dev/null; then
                log_success "MCP server already configured: $name"
            else
                claude mcp add-json -s user "$name" "$(jq -c --arg n "$name" '.[$n]' "$MCP_FILE")" \
                    && log_success "MCP server added: $name"
            fi
        done < <(jq -r 'keys[]' "$MCP_FILE")
    else
        log_warning "Skipping MCP servers (needs claude and jq)"
    fi

    log_success "Claude Code configuration completed"
    log_info "Plugins reinstall themselves on first run from enabledPlugins in settings.json"
fi

# Theme: kitty/tmux include current-theme.conf, a symlink that is not versioned.
# theme.sh creates it (and syncs nvim + Claude Code); keeps the machine's theme if one is set.
if [[ -x "$DOTFILES_DIR/theme/theme.sh" ]]; then
    read -r cur_theme cur_variant < "$DOTFILES_DIR/theme/current" 2>/dev/null || true
    "$DOTFILES_DIR/theme/theme.sh" "${cur_theme:-tokyonight}" "${cur_variant:-dark}" \
        && log_success "Theme applied" || log_warning "theme.sh failed"
fi

# Special handling for zsh - link .zshrc to home directory
if [[ -f "$DOTFILES_DIR/zsh/.zshrc" ]]; then
    create_symlink "$DOTFILES_DIR/zsh/.zshrc" "$HOME/.zshrc"
fi

# Create .zprofile if it doesn't exist (for Homebrew PATH)
if [[ ! -f "$HOME/.zprofile" ]]; then
    if [[ $(uname -m) == "arm64" ]]; then
        echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' > "$HOME/.zprofile"
    else
        echo 'eval "$(/usr/local/bin/brew shellenv)"' > "$HOME/.zprofile"
    fi
    log_success "Created .zprofile"
fi

# Node desde nvm en ~/.local/bin: lo necesitan los procesos que no leen .zshrc
# (hooks de Claude Code, MCP servers, apps lanzadas desde el Finder, launchd).
NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
if [[ -d "$NVM_DIR/versions/node" ]]; then
    nvm_default="$(cat "$NVM_DIR/alias/default" 2>/dev/null)"
    nvm_bin="$(ls -d "$NVM_DIR/versions/node/v${nvm_default#v}"*/bin 2>/dev/null | sort -V | tail -1)"
    [[ -z "$nvm_bin" ]] && nvm_bin="$(ls -d "$NVM_DIR/versions/node"/*/bin 2>/dev/null | sort -V | tail -1)"
    if [[ -n "$nvm_bin" ]]; then
        mkdir -p "$HOME/.local/bin"
        for bin in node npm npx; do
            [[ -x "$nvm_bin/$bin" ]] && ln -sfn "$nvm_bin/$bin" "$HOME/.local/bin/$bin"
        done
        log_success "Node enlazado en ~/.local/bin desde $(basename "$(dirname "$nvm_bin")")"
    fi
fi

# Setup Git configuration (if git config exists)
if [[ -f "$DOTFILES_DIR/git/config" ]]; then
    log_info "Git configuration found. You may need to update user.name and user.email"
    log_info "Run: git config --global user.name 'Your Name'"
    log_info "Run: git config --global user.email 'your.email@example.com'"
fi

# Make custom commands executable
if [[ -d "$DOTFILES_DIR/custom_commands" ]]; then
    log_info "Making custom commands executable..."
    # Only actual scripts: a shebang is what makes a file runnable on its own,
    # so READMEs and requirements.txt keep their plain mode.
    while IFS= read -r file; do
        if IFS= read -r first_line < "$file" && [[ "$first_line" == '#!'* ]]; then
            chmod +x "$file"
        fi
    done < <(find "$DOTFILES_DIR/custom_commands" -type f)
    log_success "Custom commands made executable"
fi

# Change default shell to zsh
if [[ "$SHELL" != "/bin/zsh" ]] && [[ "$SHELL" != "/usr/local/bin/zsh" ]]; then
    log_info "Changing default shell to zsh..."
    sudo chsh -s "$(which zsh)" "$USER"
    log_success "Default shell changed to zsh"
else
    log_success "Default shell is already zsh"
fi

# Install nvim plugins (if nvim is available)
if command -v nvim &> /dev/null; then
    log_info "Installing Neovim plugins..."
    nvim --headless +q 2>/dev/null || true
    log_success "Neovim plugins installation initiated"
fi

# Setup tmux plugin manager, en la ruta que carga tmux.conf
TMUX_PLUGINS="$HOME/.config/tmux/plugins"
if [[ ! -x "$TMUX_PLUGINS/tpm/tpm" ]]; then
    log_info "Installing tmux plugin manager..."
    mkdir -p "$TMUX_PLUGINS"
    # un clone del repo deja estas carpetas vacías, y TPM las da por instaladas
    find "$TMUX_PLUGINS" -mindepth 1 -maxdepth 1 -type d -empty -delete
    git clone https://github.com/tmux-plugins/tpm "$TMUX_PLUGINS/tpm"
    log_success "TPM installed"
    log_info "Run 'tmux' and press 'prefix + I' to install tmux plugins"
fi

log_success "Bootstrap complete!"
log_info "Please restart your terminal or run 'source ~/.zshrc' to apply changes"
log_info "You may need to:"
log_info "  1. Update Git user config: git config --global user.name/email"
log_info "  2. Install tmux plugins: prefix + I in tmux"
log_info "  3. Setup any API keys or secrets in ~/.config/zsh/.zshsecrets"
log_info "  4. In Rex, cmd+shift+p > 'Aplicar setup de kitty' (theme, font and keyboard)"
