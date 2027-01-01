# Dotfiles Configuration

A comprehensive macOS development environment configuration repository designed for easy portability and quick setup on new machines.

## Quick Setup

1. **Clone the repository:**
   ```bash
   git clone <your-repo-url> ~/.config
   cd ~/.config
   ```

2. **Install what is missing and apply the configs:**
   ```bash
   ./install.sh
   ```
   It skips what is already installed and runs `bootstrap.sh` at the end, so it is safe to
   re-run. To only re-apply the configs, run `./bootstrap.sh`.

3. **Restart your terminal or source the configuration:**
   ```bash
   source ~/.zshrc
   ```

## What's Included

### Core Configuration
- **nvim/**: Neovim configuration with LazyVim, plugins, and custom settings
- **zsh/**: Zsh configuration with aliases, functions, and environment variables
- **rex/**: Rex configuration, the main terminal and multiplexer (see `rex/CLAUDE.md`)
- **kitty/**, **tmux/**: previous terminal setup, kept as a fallback
- **git/**: Git configuration and aliases

### Development Tools
- **cursor/**: Cursor IDE configuration
- **claude/**: Claude Code configuration, symlinked into `~/.claude` (see `claude/README.md`)
- **raycast/**: Raycast app launcher settings
- **gh/**: GitHub CLI configuration
- **zathura/**: PDF viewer configuration

### Hardware
- **ergodox/**: Ergodox keyboard layout and Wally software configuration
- **custom_commands/**: Custom shell commands and scripts

## Scripts

### install.sh
Installs all necessary software and tools including:
- Homebrew and essential CLI tools (git, zsh, tmux, neovim, fzf, ripgrep, etc.)
- oh-my-zsh with its plugins, and Claude Code
- Development tools (Node.js, Python, Go, Rust)
- GUI applications (Rex, Kitty, Cursor, Raycast, AltTab, OrbStack, Karabiner) and the Hack Nerd Font
- Package managers (pnpm, pyenv, uv)

To add software, append it to `CORE_TOOLS`, `DEV_TOOLS` or `CASK_APPS`. If something fails to
install, the script continues and lists it at the end.

### bootstrap.sh
Sets up the dotfiles by:
- Creating symbolic links for all configuration directories
- Setting up shell configuration
- Installing Neovim plugins
- Installing tmux plugin manager
- Making custom commands executable

## Manual Setup Steps

After running the scripts, you may need to:

1. **Configure Git:**
   ```bash
   git config --global user.name "Your Name"
   git config --global user.email "your.email@example.com"
   ```

2. **Apply the Rex look:** in Rex, `cmd+shift+p` > "Aplicar setup de kitty" (theme, font, keyboard)

3. **Install tmux plugins** (only if you use tmux):
   - Start tmux: `tmux`
   - Press `prefix + I` to install plugins

4. **Setup secrets:**
   - Create `~/.config/zsh/.zshsecrets` for API keys and sensitive environment variables

5. **Configure applications:**
   - Import Raycast settings if needed
   - Configure Cursor extensions and settings

## Customization

- Modify configurations in their respective directories
- Add custom shell functions to `zsh/`
- Add custom commands to `custom_commands/`
- Update plugin lists in `nvim/` configurations

## Supported Platforms

- macOS (Intel and Apple Silicon)
