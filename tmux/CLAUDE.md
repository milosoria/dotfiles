# tmux

## Barra

Una fila con todas las ventanas (`status on`; `status-format[0]` es el default de tmux, solo con
marcadores de overflow `‹ ›` apagados). Antes eran 2 filas (repos/servers y Claude) con
numeración por fila; se sacó porque ya solo se usan tabs con agentes. El número es `#I` y
`prefix + N`/`n`/`p` son los de tmux, escritos explícitos para que un `prefix + r` deshaga la
versión vieja. Probado y descartado: filas vacías arriba y abajo como margen (tmux solo tiene
líneas enteras y se ve pesado).

Nombres completos en una fila: si no caben, tmux esconde las de los lados tras `‹ ›` y la
activa siempre queda a la vista. Probado y descartado: cortar los nombres de las inactivas al
espacio disponible (con 10 tabs quedan ~9 caracteres y no se distingue cuál es cuál).
`status-right` llama a gitmux, que hoy no está instalado, así que queda vacío.

Estilo al estilo de Rex: las inactivas son solo texto (número en `@tab-muted`, nombre en
`@tab-fg`), y la actual es un bloque rectangular con fondo `@accent` y texto
oscuro `@tab-active-fg` (antes era una píldora con bordes powerline; se sacó). En
la actual el punto de Claude va oscuro porque sobre el acento los colores de estado no se leen,
pero conserva la forma (○ te toca, spinner trabajando, ■ pide permiso), y el número va sin negrita (`dim` sobre el acento casi no se ve).
Entre todas las tabs va `│` (`@tab-sep`, por `window-status-separator`). Cada tab lleva un
espacio por fuera y otro por dentro (en la actual, con fondo `@accent`), así
todas ocupan lo mismo y no saltan al cambiar. Probado y descartado: esconder el separador
junto a la activa con `next_window_active`, que no es confiable al dibujar la barra. La barra tiene fondo sólido (`status-style` en cada tema): kitty aplica opacidad y
blur solo al fondo default y dibuja opaco cualquier otro, así que la barra queda como una
franja plana separada de la zona translúcida. Por eso los `bg=default` de los formatos son el
fondo de la barra, no transparencia. Los `@tab-*` los define cada tema en `themes/`. Ojo: dentro
de un `#{?}` no puede haber comas sueltas (`#[fg=x,bold]`): ahí va un `#[...]` por atributo.

## Buscador de panes (`prefix + f`)

`pane-finder.sh` en un `display-popup` sin borde (el borde lo dibuja fzf), sin preview. Primero
repos/servers y después Claude con su punto de estado y el nombre del tab.
De Claude va solo la sesión principal de cada ventana (pane de menor índice, la misma regla del
namer), no los subagentes. Si el título de la sesión no es el nombre del tab (rename a mano, o
un título que cambió después), va en una columna gris aparte, y también se puede buscar por él. Alinea columnas en perl porque `printf` de awk cuenta bytes y los
íconos y acentos las corren. Los colores salen del tema.

## Nombre de las ventanas

`claude-window-name.sh` nombra cada ventana con el título de la sesión de Claude Code que corre
en ella, leyendo `#{pane_title}` (Claude lo publica por OSC como `✳ <título>`).

No usar hooks de Claude para esto: `/rename` es un comando `local-jsx` y no dispara
`UserPromptSubmit` ni `Stop`, así que ningún hook se entera del rename. El título del pane sí se
actualiza al instante.

Disparadores: el watcher de `claude-window-state.sh` cada 2s, más los hooks
`after-select-window`, `client-attached` y `window-pane-changed` para que se vea al instante
cuando interactuás con tmux. Nada de esto pasa por `status-right`, que quedó solo para gitmux.

Estado por pane: `@claude-name` (nombre que puso el script) y `@claude-title` (último título
visto). Sirven de filtro en tmux, así que la pasada normal es una sola llamada sin renombrar.
El hook `SessionEnd` de `~/.claude/settings.json` los limpia y devuelve `automatic-rename on`.

## Marca de estado

`claude-window-state.sh` pinta una marca antes del nombre con el estado de la sesión de Claude
Code que corre en la ventana:

| Punto | Estado | Lo pone |
|-------|--------|---------|
| spinner verde animado (`⠋⠙⠹…`) | trabajando | `UserPromptSubmit`, `PostToolUse` |
| amarillo hueco (○) | terminó, te toca a vos | `Stop`, `SessionStart` |
| `■` rojo (stop) | pide autorización | `PermissionRequest`, `Notification` de tipo permiso |

`Notification` cubre tanto "necesito permiso" como "hace rato que no escribís", así que el
script mira `notification_type` del payload (`permission_prompt` y `worker_permission_prompt`
van a rojo, `idle_prompt` y `agent_completed` a amarillo) en vez de tratarlos igual.

### Notificaciones de kitty

Los mismos eventos (`PermissionRequest`, `Stop`, `Notification`) disparan además
`~/.claude/hooks/kitty-notify.sh`, que avisa con una notificación de kitty titulada con la tab
(`#{window_index} #W`). Necesita `allow-passthrough all`: con `on` tmux descarta el escape si el
pane no está a la vista, que es justo cuando el aviso sirve.

El canal nativo de Claude Code va apagado (`preferredNotifChannel: notifications_disabled` en
`claude/settings.json`): mandaba un "Claude is waiting for your input" genérico, sin la tab. Los
hooks `Notification` corren igual con el canal apagado.

### Spinner

`claude-spinner.sh` anima la marca de las ventanas trabajando: avanza el cuadro en `@spin`
(braille `⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏`, cada 0.12s. Probados y descartados: `◐◓◑◒` y el braille denso `⣾⣽⣻`, más alto) y hace `refresh-client -S`, porque la barra solo se repinta cada
`status-interval`. Solo anima mientras alguna ventana está en `busy`; si no, revisa una vez por
segundo sin repintar. Medido: ~0.4% de CPU el script mientras anima. Un solo spinner por
servidor (`@claude-spinner` con su PID, como el watcher); lo arranca `tmux.conf` y lo revive
`client-attached`.

### Respaldo para las sesiones que no cargaron los hooks

Una sesión solo toma los hooks al arrancar, así que las que ya estaban abiertas no reportan
nada y quedarían mintiendo. Para esas está `claude-window-state.sh sync`, que deduce el estado
de `#{window_activity}`: una sesión trabajando repinta su spinner cada segundo, una idle no
imprime nada (medido: 1s contra 118s). Nunca pisa a un pane que sí reporta por hook, porque los
hooks son exactos y al instante mientras que esto es una inferencia.

Lo corre `claude-window-state.sh watch`, un loop cada 2s que arranca `tmux.conf` y que también
llama a `claude-window-name.sh`: ~18ms por vuelta las dos cosas, menos de lo que cuesta un
refresh de gitmux. No va por `status-interval` porque ese lo comparte con gitmux (150-350ms por refresh),
que es la razón de que esté en 15s. Hay un solo watcher por servidor: el dueño anota su PID en
la opción global `@claude-watcher`, así que recargar el config no lo duplica, y el hook
`client-attached` lo revive si murió.

### Detalles

La marca es estado, no aviso: sobrevive a que pases por la ventana. Solo la mueve el propio
Claude al cambiar de estado, y `SessionEnd` la borra. Si queda huérfana (sesión muerta sin
`SessionEnd`), `claude-window-state.sh clear` limpia la ventana actual.

Estado: opción de pane `@claude-state`, agregada en `@claude-alert` de la ventana (`wait` gana
a `idle`, `idle` a `busy`). El punto lo dibuja `@claude-mark`, que `window-status-format`
expande con `#{E:}`. Amarillo hueco es además el default de una ventana de claude sin estado; la
señal de "esto es claude" es `@claude-name`, que pone `claude-window-name.sh` y borra
`SessionEnd`.

Los scripts cierran con `refresh-client -S`. Sin eso la marca tarda hasta un `status-interval`
(15s) en aparecer, que es lo mismo que no funcionar.

## Resurrect de sesiones de Claude

Al restaurar (continuum, al prender), cada pane que tenía Claude Code vuelve a abrir su misma
conversación con `claude <flags> --resume <id>`.

- El hook `SessionStart` de `claude/settings.json` anota el `session_id` en la opción de pane
  `@claude-session` (se actualiza en `/clear` y `/resume`); `SessionEnd` la borra, así que una
  sesión cerrada a mano no se restaura.
- `claude-resurrect.sh` es el `@resurrect-hook-post-save-layout`: reescribe el comando guardado
  de esos panes. Conserva los flags del comando original (sin `--resume`/`--continue`); si ps
  guardó otra cosa (pane lanzado directo con claude, ps toma un hijo MCP) usa
  `--dangerously-skip-permissions`.
- `@resurrect-processes 'claude'` hace que el restore corra esos comandos. Sin `~`, así no
  matchea los `node -e ...claude-mem...` que a veces quedan guardados.
- Continuum guarda cada 5 min: al apagar se pierde lo abierto después del último save.

## Visor de archivos de Claude (`show-file`)

"Muéstrame el archivo" / "llévame a la línea N" hace que Claude corra
`claude/scripts/nvim-open.sh <archivo>[:línea]` (skill `claude/skills/show-file`, permitido
en `settings.json`). La primera vez abre un pane vertical con nvim a la derecha. Las
siguientes reutiliza ese pane y le manda `:edit +línea` por `--remote-expr` con `execute()`. En
ambos casos el foco pasa a nvim.

No usar `--remote-send`: pasa por los mappings, y `<C-\>` (el que se usa para salir a modo normal)
es `TmuxNavigatePrevious` de vim-tmux-navigator, que devuelve el foco al pane de Claude.

Hay un visor por ventana. El pane guarda en `@claude-viewer` la ruta de su socket
(`/tmp/nvim-claude-<win>-<pid>.sock`). Cada visor tiene un socket único: con uno compartido, el
nvim viejo al morir borraba el socket del nuevo. Si nvim no responde (cerraste con `:q` o el
pane murió), el script mata el pane y abre otro.

<claude-mem-context>

</claude-mem-context>