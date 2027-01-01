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

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"

# Lo que falla se anota y se sigue: un paquete roto no puede dejar el Mac a medias
FAILED=()

try_install() {
    local name="$1"
    shift
    log_info "Installing $name..."
    if "$@"; then
        log_success "$name installed"
    else
        log_error "$name failed"
        FAILED+=("$name")
    fi
}

# Entradas "formula:comando" (o solo "formula" si se llaman igual). Se salta si el comando
# ya existe, aunque no lo haya instalado brew.
install_formulae() {
    local entry formula cmd
    for entry in "$@"; do
        formula="${entry%%:*}"
        cmd="${entry##*:}"
        if command -v "$cmd" &> /dev/null || brew list --formula "$formula" &> /dev/null; then
            log_success "$formula already installed"
        else
            try_install "$formula" brew install --formula "$formula"
        fi
    done
}

# Entradas "cask:ruta". Se salta si la ruta ya existe: brew falla si la app se bajó a mano.
install_casks() {
    local entry cask path
    for entry in "$@"; do
        cask="${entry%%:*}"
        path="${entry#*:}"
        if [[ -e "$path" ]] || brew list --cask "$cask" &> /dev/null; then
            log_success "$cask already installed"
        else
            try_install "$cask" brew install --cask "$cask"
        fi
    done
}

clone_if_missing() {
    local url="$1" dest="$2"
    if [[ -d "$dest" ]]; then
        log_success "$(basename "$dest") already installed"
    else
        try_install "$(basename "$dest")" git clone --depth 1 "$url" "$dest"
    fi
}

# Check if running on macOS
if [[ "$OSTYPE" != "darwin"* ]]; then
    log_error "This script is designed for macOS only"
    exit 1
fi

log_info "Starting macOS development environment setup..."

# Install Xcode Command Line Tools
if ! command -v git &> /dev/null; then
    log_info "Installing Xcode Command Line Tools..."
    xcode-select --install
    log_success "Xcode Command Line Tools installation initiated"
else
    log_success "Xcode Command Line Tools already installed"
fi

# Install Homebrew
if ! command -v brew &> /dev/null; then
    log_info "Installing Homebrew..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

    # Add Homebrew to PATH for Apple Silicon Macs
    if [[ $(uname -m) == "arm64" ]]; then
        echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> ~/.zprofile
        eval "$(/opt/homebrew/bin/brew shellenv)"
    else
        echo 'eval "$(/usr/local/bin/brew shellenv)"' >> ~/.zprofile
        eval "$(/usr/local/bin/brew shellenv)"
    fi
    log_success "Homebrew installed"
else
    log_success "Homebrew already installed"
fi

# Update Homebrew
log_info "Updating Homebrew..."
brew update || log_warning "brew update failed, continuing"

# Install essential CLI tools
log_info "Installing essential CLI tools..."

# Core tools
CORE_TOOLS=(
    "git"
    "zsh"
    "tmux"
    "neovim:nvim"
    "fzf"
    "ripgrep:rg"
    "fd"
    "bat"
    "eza"
    "zoxide"
    "starship"
    "gh"
    "lazygit"
    "jq"
    "yq"
)

install_formulae "${CORE_TOOLS[@]}"

# Install development tools
log_info "Installing development tools..."

DEV_TOOLS=(
    "nvm"
    "pnpm"
    "python@3.11:python3.11"
    "pyenv"
    "uv"
    "go"
)

install_formulae "${DEV_TOOLS[@]}"

# Install GUI applications via Homebrew Cask
log_info "Installing GUI applications..."

CASK_APPS=(
    "rex-app:/Applications/Rex.app"
    "font-hack-nerd-font:$HOME/Library/Fonts/HackNerdFontMono-Regular.ttf"
    "kitty:/Applications/kitty.app"
    "cursor:/Applications/Cursor.app"
    "raycast:/Applications/Raycast.app"
    "alt-tab:/Applications/AltTab.app"
    "orbstack:/Applications/OrbStack.app"
    "karabiner-elements:/Applications/Karabiner-Elements.app"
    "zulu@17:/Library/Java/JavaVirtualMachines/zulu-17.jdk"
)

install_casks "${CASK_APPS[@]}"

# oh-my-zsh y los plugins que carga .zshrc. Con git clone y no con su instalador, que
# reemplaza ~/.zshrc.
log_info "Installing oh-my-zsh..."
OMZ="$HOME/.oh-my-zsh"
clone_if_missing https://github.com/ohmyzsh/ohmyzsh "$OMZ"
clone_if_missing https://github.com/jeffreytse/zsh-vi-mode "$OMZ/custom/plugins/zsh-vi-mode"
clone_if_missing https://github.com/zsh-users/zsh-autosuggestions "$OMZ/custom/plugins/zsh-autosuggestions"
clone_if_missing https://github.com/zsh-users/zsh-syntax-highlighting "$OMZ/custom/plugins/zsh-syntax-highlighting"
clone_if_missing https://github.com/agkozak/zsh-z "$OMZ/custom/plugins/zsh-z"

# Claude Code (instalador nativo, queda en ~/.local/bin)
export PATH="$PATH:$HOME/.local/bin"
if command -v claude &> /dev/null; then
    log_success "Claude Code already installed"
else
    try_install "claude" bash -c 'set -o pipefail; curl -fsSL https://claude.ai/install.sh | bash'
fi

# Setup Rust. El rustup de brew es keg-only y no queda en el PATH; el oficial usa ~/.cargo/bin,
# que .zshrc ya agrega.
if command -v rustup &> /dev/null || [[ -x "$HOME/.cargo/bin/rustup" ]]; then
    log_success "Rust already installed"
else
    try_install "rustup" bash -c 'set -o pipefail; curl -fsSL https://sh.rustup.rs | sh -s -- -y --no-modify-path'
fi

# Setup Python (solo si pyenv no tiene ninguna versión, para no cambiar la global)
if command -v pyenv &> /dev/null; then
    if [[ -n "$(pyenv versions --bare)" ]]; then
        log_success "Python already set up in pyenv"
    else
        try_install "python 3.11.0" bash -c 'pyenv install 3.11.0 && pyenv global 3.11.0'
    fi
fi

# Setup Node.js (nvm es la fuente de la verdad, no hay node de Homebrew)
if [ -s "/opt/homebrew/opt/nvm/nvm.sh" ]; then
    log_info "Setting up Node.js with nvm..."
    export NVM_DIR="$HOME/.nvm"
    mkdir -p "$NVM_DIR"
    . "/opt/homebrew/opt/nvm/nvm.sh"
    if [ ! -f "$NVM_DIR/alias/default" ]; then
        install_node() { nvm install --lts && nvm alias default "$(nvm current)"; }
        try_install "node" install_node
    else
        log_success "Node.js $(nvm current) ready"
    fi
fi

# Las configs van al final: bootstrap.sh necesita claude, nvim y node ya instalados
log_success "Installation complete, applying configs..."
"$SCRIPT_DIR/bootstrap.sh" || FAILED+=("bootstrap.sh")

if (( ${#FAILED[@]} )); then
    log_error "Could not install: ${FAILED[*]}"
    log_info "Fix them and run this script again, it skips what is already installed"
    exit 1
fi
