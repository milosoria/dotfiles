eval "$(starship init zsh)"
# ZSH_THEME=021011
DISABLE_AUTO_TITLE=true # Add wisely, as too many plugins slow down shell startup.
plugins=(zsh-vi-mode git dircycle zsh-autosuggestions zsh-syntax-highlighting zsh-z)

# Path to your oh-my-zsh installation.
export ZSH="$HOME/.oh-my-zsh"
ZSH_DISABLE_COMPFIX=true   # salta compaudit (revisión de permisos de completions) en cada shell
source $ZSH/oh-my-zsh.sh
zstyle ':omz:update' mode auto # update automatically without asking

# Homebrew
eval "$(/opt/homebrew/bin/brew shellenv)"

# User configuration
export GIT_EDITOR="nvim"
export VISUAL="nvim"
export EDITOR="nvim"
export editor="nvim"
export ZDOTDIR=$HOME/.config/zsh
export PATH=$PATH:$HOME/.cargo/bin
export PATH=$PATH:$HOME/Library/Python/3.9/bin
## Android Studio shit
export ANDROID_HOME=$HOME/Library/Android/sdk
export PATH=$PATH:$ANDROID_HOME/emulator
export PATH=$PATH:$ANDROID_HOME/platform-tools
## Add RUST VDHL
export PATH=$PATH:$HOME/.local/share/rust_hdl/target/release
## Add JAVA
export JAVA_HOME=/Library/Java/JavaVirtualMachines/zulu-17.jdk/Contents/Home
## Add android home
export ANDROID_HOME=$HOME/Library/Android/sdk
export PATH=$PATH:$ANDROID_HOME/emulator
export PATH=$PATH:$ANDROID_HOME/platform-tools
## Add Go
export GOPATH=$HOME/go
export PATH=$PATH:$GOROOT/bin:$GOPATH/bin
export PATH=$PATH:$GOPATH/bin   # GOPATH ya está arriba; `go env` costaba ~130ms por shell
## Dont use docker desktop tools
export DOCKER_BUILDKIT=0
export COMPOSE_DOCKER_CLI_BUILD=0
## NVM: lazy. El node de la versión "default" entra al PATH sin cargar nvm, para que
## también lo vean los procesos no interactivos (hooks de Claude Code, MCP, cron).
## nvm se carga al primer uso, solo para cambiar de versión.
export NVM_DIR="$HOME/.nvm"
if [[ -r "$NVM_DIR/alias/default" ]]; then
  _nvm_bin=("$NVM_DIR/versions/node/v${${$(<"$NVM_DIR/alias/default")}#v}"*/bin(N/On))
  (( ${#_nvm_bin} )) || _nvm_bin=("$NVM_DIR/versions/node"/*/bin(N/On))
  [[ -n "${_nvm_bin[1]}" ]] && export PATH="${_nvm_bin[1]}:$PATH"
  unset _nvm_bin
fi
nvm() {
  unfunction nvm
  [ -s "/opt/homebrew/opt/nvm/nvm.sh" ] && \. "/opt/homebrew/opt/nvm/nvm.sh"
  [ -s "/opt/homebrew/opt/nvm/etc/bash_completion.d/nvm" ] && \. "/opt/homebrew/opt/nvm/etc/bash_completion.d/nvm"
  nvm "$@"
}

# Source customs
source $HOME/.config/custom_commands/custom_commands.sh
source $HOME/.config/zsh/zsh-aliases

# Created by `pipx` on 2024-05-27 14:00:57
export PATH="$PATH:$HOME/.local/bin"
export no_proxy=*
source $HOME/.config/zsh/.zshsecrets

if [ -z "$TMUX" ] && [ "$TERM" = "xterm-kitty" ]; then
  tmux attach || exec tmux new-session && exit;
fi

# Rex soporta imágenes en la terminal, pero Claude Code no lo reconoce y no muestra el preview
# al pegar una imagen. Esta variable (no documentada, sacada del binario) lo fuerza
[ "$TERM_PROGRAM" = "rex" ] && export CLAUDE_CODE_FORCE_TERMINAL_IMAGES=1

export PYENV_ROOT="$HOME/.pyenv"
[[ -d $PYENV_ROOT/bin ]] && export PATH="$PYENV_ROOT/bin:$PATH"
eval "$(pyenv init - --no-rehash zsh)"   # sin rehash en cada shell (~400ms); pyenv rehash a mano tras instalar

# The next line updates PATH for the Google Cloud SDK.
if [ -f "$HOMEBREW_PREFIX/share/google-cloud-sdk/path.zsh.inc" ]; then . "$HOMEBREW_PREFIX/share/google-cloud-sdk/path.zsh.inc"; fi

# The next line enables shell command completion for gcloud.
if [ -f "$HOMEBREW_PREFIX/share/google-cloud-sdk/completion.zsh.inc" ]; then . "$HOMEBREW_PREFIX/share/google-cloud-sdk/completion.zsh.inc"; fi

# pnpm
export PNPM_HOME="$HOME/Library/pnpm"
case ":$PATH:" in
  *":$PNPM_HOME:"*) ;;
  *) export PATH="$PNPM_HOME:$PATH" ;;
esac
# pnpm end

export FZF_TMUX_OPTS="-p 80%,60%"
export FZF_CTRL_T_OPTS="--border=rounded --prompt='  ' --bind='tab:down,shift-tab:up'"
export FZF_CTRL_R_OPTS="--border=rounded --prompt='  ' --bind='tab:down,shift-tab:up'"
export FZF_ALT_C_OPTS="--border=rounded --prompt='  ' --bind='tab:down,shift-tab:up'"
source <(fzf --zsh)
# zsh-vi-mode overrides keybindings after init; re-source fzf bindings here
zvm_after_init_commands+=('source <(fzf --zsh)')

# bun completions
[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"

# bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"

export CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS="1"

alias claude-mem="$HOME/.bun/bin/bun \"$HOME/.claude/plugins/marketplaces/thedotmack/plugin/scripts/worker-service.cjs\""
alias gcal="~/.gcal-cli/bin/python3 ~/.gcal-cli/gcal.py"

# Turso
export PATH="$PATH:$HOME/.turso"
