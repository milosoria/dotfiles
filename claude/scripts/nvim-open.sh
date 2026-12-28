#!/usr/bin/env bash
# Abre un archivo en nvim, en un pane vertical a la derecha del pane de Claude.
# Reutiliza el mismo pane visor y le pasa el foco. Funciona en tmux (un visor por ventana) y en
# Rex sin tmux (un visor por pane de Claude).
#
# Uso: nvim-open.sh <archivo>[:línea[:col]] [línea]
set -euo pipefail

if [ -n "${TMUX:-}" ] && [ -n "${TMUX_PANE:-}" ]; then
  mux=tmux
elif [ -n "${REX_BLOCK:-}" ] && command -v rex >/dev/null; then
  mux=rex
else
  echo "nvim-open: no estoy dentro de tmux ni de Rex" >&2; exit 1
fi

arg="${1:?uso: nvim-open.sh <archivo>[:línea] [línea]}"
line="${2:-}"
if [ -z "$line" ] && [ ! -e "$arg" ] && [[ "$arg" =~ ^(.+):([0-9]+)(:[0-9]+)?$ ]]; then
  arg="${BASH_REMATCH[1]}"
  line="${BASH_REMATCH[2]}"
fi
[ -e "$arg" ] || { echo "nvim-open: no existe $arg" >&2; exit 1; }
file="$(cd "$(dirname "$arg")" && pwd -P)/$(basename "$arg")"

# Le dice al nvim visor (vivo en $sock) que abra el archivo. --remote-expr y no --remote-send:
# este último pasa por los mappings, y <C-\> es TmuxNavigatePrevious (vim-tmux-navigator), que
# devolvía el foco a Claude.
remote_edit() {
  local sq="'" q
  q="${file//$sq/$sq$sq}"
  nvim --server "$sock" --remote-expr \
    "execute(['stopinsert', 'edit ${line:++$line }' . fnameescape('$q')${line:+, 'normal! zz'}])" >/dev/null
}

if [ "$mux" = rex ]; then
  # Rex no tiene opciones por pane como @claude-viewer: el socket y el bloque del visor van en
  # archivos con el id del pane de Claude.
  key="${REX_BLOCK##*-}"
  sock="/tmp/nvim-claude-rex-$key.sock"
  state="/tmp/nvim-claude-rex-$key.block"
  viewer="$(cat "$state" 2>/dev/null || true)"
  if [ -n "$viewer" ] && nvim --server "$sock" --remote-expr 1 >/dev/null 2>&1; then
    remote_edit
    rex focus "$viewer" >/dev/null
    echo "nvim-open: $file${line:+:$line} (pane $viewer)"
    exit 0
  fi
  [ -n "$viewer" ] && rex block close "$viewer" >/dev/null 2>&1 || true
  rm -f "$sock"
  args=(nvim --listen "$sock")
  [ -n "$line" ] && args+=("+$line" -c 'normal! zz')
  args+=("$file")
  # --interactive: el pane carga el .zshrc (PATH, y TERM_PROGRAM=rex para los atajos de nvim)
  new="$(rex split -b "$REX_BLOCK" --split right --interactive -c "$PWD" --json -- "${args[@]}" |
    python3 -c 'import sys, json; print(json.load(sys.stdin)["block_ids"][0])')"
  echo "$new" > "$state"
  rex focus "$new" >/dev/null
  echo "nvim-open: $file${line:+:$line} (pane nuevo $new)"
  exit 0
fi

win="$(tmux display -p -t "$TMUX_PANE" '#{window_id}')"

# Pane visor existente en esta ventana; @claude-viewer guarda la ruta de su socket
read -r viewer sock < <(tmux list-panes -t "$win" -F '#{pane_id} #{@claude-viewer}' | awk '$2 != "" {print; exit}') || true

if [ -n "${viewer:-}" ] && nvim --server "$sock" --remote-expr 1 >/dev/null 2>&1; then
  remote_edit
  tmux select-pane -t "$viewer"
  echo "nvim-open: $file${line:+:$line} (pane $viewer)"
  exit 0
fi

# Visor muerto o inexistente: limpiar y abrir uno nuevo
[ -n "${viewer:-}" ] && tmux kill-pane -t "$viewer"
sock="/tmp/nvim-claude-${win#@}-$$.sock"
rm -f "$sock"

args=(nvim --listen "$sock")
[ -n "$line" ] && args+=("+$line" -c 'normal! zz')
args+=("$file")

new="$(tmux split-window -h -P -F '#{pane_id}' -t "$TMUX_PANE" -c "$PWD" -- "${args[@]}")"
tmux set-option -p -t "$new" @claude-viewer "$sock"
echo "nvim-open: $file${line:+:$line} (pane nuevo $new)"
