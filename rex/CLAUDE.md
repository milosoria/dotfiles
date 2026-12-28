# Rex

Terminal y multiplexor principal (reemplaza a kitty + tmux, que quedan como respaldo). Se instala
con el cask `rex-app`. La config vive en `~/.config/rex` y Rex la lee de ahí sin symlink.

- `init.lua`: keybindings migrados de `tmux/tmux.conf` y `kitty/kitty.conf`, con el mismo
  prefijo `ctrl+a`. Recargar con `rex config reload` (o `prefix + r`). Validar con
  `rex config check` y `rex keymap --json` (`diagnostics` tiene que quedar vacío).
- `themes/gruvbox-material-dark`: el tema de kitty, en formato Ghostty.

## Ajustes de la app

Fuente, tema, cursor en bloque, teclado (`right_sends_alt`) e íconos de tabs en gris son ajustes
del cliente, no del servidor: no se pueden poner con `rex.set`. Están en la acción `kitty_look`
("Aplicar setup de kitty" en la paleta). Hay que correrla a mano en un Mac nuevo.

Remote Control está apagado, así que `rex -C <cliente> do ...` falla y Claude no puede aplicar
ajustes de la app ni probar acciones que abren UI. Hay que pedirle al usuario que las pruebe.

## Acciones propias

- `close_pane_or_tab` (`prefix + backspace`): `pane.close` no cierra la tab si es su último
  pane, así que cuenta los panes y usa `client.tab.close` en ese caso.
- `tab_finder` (`prefix + f`): buscador de tabs con `rex.ui.pick` (la paleta de Rex: tamaño y
  posición fijos). Muestra número, nombre, carpeta y estado del agente. Lecciones:
  - `rex.ui.pick` va directo, nunca dentro de `pcall`: ahí la lista no se muestra y la acción
    queda colgada sin error.
  - Para saltar se usa `client.tab.goto` por índice. `rex.session.focus_window` cambia la tab
    activa en el servidor, pero la app conectada no la sigue.
  - `rex.client.perform` no existe en las acciones del config.
- ctrl+h/j/k/l: si el proceso de adelante es nvim, deja pasar la tecla; si no, mueve el foco
  entre panes. En nvim lo atiende un atajo de `nvim/lua/config/keymaps.lua` (solo en Rex): mueve
  entre splits y, en el borde, llama a `rex focus`. vim-tmux-navigator no sirve en Rex porque
  solo habla con tmux, y el atajo va en keymaps.lua porque LazyVim pisa ctrl+h/j/k/l después
  de cargar los plugins.

## Claude Code en Rex

- `zsh/.zshrc` exporta `CLAUDE_CODE_FORCE_TERMINAL_IMAGES=1` cuando `TERM_PROGRAM=rex`: Rex
  soporta imágenes, pero Claude Code solo las dibuja en terminales que reconoce por nombre. Sin
  esto no hay preview al pegar una imagen. Es una variable no documentada. `/restart` hereda el
  entorno viejo: para tomarla hay que salir y relanzar desde un shell nuevo.
- `rex skill setup` instaló `claude/skills/rex` y un hook `SessionStart` en
  `claude/settings.json`.
- `show-file` (`claude/scripts/nvim-open.sh`): en Rex abre el visor con `rex split` a la derecha
  del pane de Claude y lo reutiliza por su socket. Como Rex no tiene opciones por pane, el socket
  y el id del bloque visor van en `/tmp/nvim-claude-rex-<id del pane de Claude>.{sock,block}`.
- Notificaciones y estado de agentes: los da Rex solo (barra de actividad, `prefix + a`). Los
  hooks de tmux (`claude-window-state.sh`) no hacen nada fuera de tmux.
- `.zshrc` solo hace auto-attach a tmux con `TERM=xterm-kitty`, así que en Rex no se abre tmux.

## Pendientes a vigilar

- **Número de tab en la tab.** Rex 1.0.2 no tiene ajuste para mostrarlo (revisado en settings y
  en toda la doc el 2026-12-28). Al actualizar Rex, buscarlo en el changelog y en
  `rex -C <cliente> actions | grep client.setting.interface.tabs`. Si sale, agregarlo a
  `kitty_look`. Descartado por ahora: un watcher que renombre tabs con el número (tapa el título
  de Claude y es otra pieza que mantener).
- **Ícono de Claude sin fondo en la tab.** En el hover y la barra de actividad Rex dibuja el ✳
  de Claude sin fondo, pero en la tab siempre lo dibuja como un cuadrado. Rex 1.0.2 no tiene ajuste
  para cambiar la forma (solo color y cantidad: `client.setting.interface.tabs.*`). Hoy queda en
  gris (`tabs.color = never` en `kitty_look`). Al actualizar Rex, revisar si apareció la opción.
- **Notificaciones duplicadas.** `claude/hooks/kitty-notify.sh` sigue corriendo en Rex. Si Rex
  entiende OSC 99 llegarían dos avisos por evento: en ese caso, que el hook salga cuando
  `TERM_PROGRAM=rex`.
