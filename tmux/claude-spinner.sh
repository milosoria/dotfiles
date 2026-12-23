#!/bin/bash
# Anima el spinner de las ventanas de Claude que están trabajando (@claude-alert = busy).
#
# El status bar de tmux solo se repinta cada status-interval (15s), así que este loop avanza
# el cuadro en la opción global @spin y fuerza el repintado. Solo anima mientras haya alguna
# ventana trabajando; si no, revisa una vez por segundo y no repinta nada.
#
# Un solo spinner por servidor: el dueño anota su PID en @claude-spinner (mismo patrón que el
# watcher de claude-window-state.sh). Lo arranca tmux.conf y lo revive el hook client-attached.

frames=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏)
TICK=0.12      # segundos por cuadro
CHECK_EVERY=8  # cuadros entre revisiones de dueño y de ventanas trabajando

old=$(tmux show -gqv @claude-spinner 2>/dev/null)
[ -n "$old" ] && [ "$old" != "$$" ] && kill -0 "$old" 2>/dev/null && exit 0
tmux set -g @claude-spinner $$ 2>/dev/null || exit 0

busy() { [ -n "$(tmux list-windows -a -f '#{==:#{@claude-alert},busy}' -F x 2>/dev/null)" ]; }
owner() { [ "$(tmux show -gqv @claude-spinner 2>/dev/null)" = "$$" ]; }

i=0
while owner; do
  if busy; then
    for _ in $(seq $CHECK_EVERY); do
      tmux set -g @spin "${frames[i % ${#frames[@]}]}" \; refresh-client -S 2>/dev/null || exit 0
      i=$((i + 1))
      sleep $TICK
    done
  else
    sleep 1
  fi
done
exit 0
