-- Rex: port de kitty + tmux (tmux/tmux.conf y kitty/kitty.conf).
-- Recargar: `rex config reload` (o prefix + r). Ver lo cargado: `rex keymap`.

local P = "ctrl+a>" -- prefijo, igual que tmux

-- prefix + prefix manda ctrl+a a la terminal (inicio de línea en zsh)
rex.bind(P .. "ctrl+a", "pane.send_key", { key = "ctrl+a" })

-- splits y tabs
rex.bind(P .. "[Backslash]", "pane.split", { direction = "right" })
rex.bind(P .. "[Minus]", "pane.split", { direction = "down" })
rex.bind(P .. "t", "client.tab.new")
rex.bind(P .. "r", "client.config.reload")

-- cerrar como kill-pane de tmux: cierra el pane y, si era el último de la tab, la tab.
-- pane.close de Rex no cierra la tab cuando le queda un solo pane, por eso esta acción
local function panes_in_tab(block_id)
  local view = rex.session.view{}
  for _, w in ipairs(view and view.windows or {}) do
    local n, has = 0, false
    for _, l in ipairs(w.layers or {}) do
      for _, b in ipairs(l.blocks or {}) do
        n = n + 1
        if b.block_id == block_id then has = true end
      end
    end
    if has then return n end
  end
  return 0
end
rex.action{
  name = "close_pane_or_tab",
  title = "Cerrar pane (o la tab si es el último)",
  run = function(ctx)
    if panes_in_tab(ctx.block_id) <= 1 then
      rex.client.queue("client.tab.close")
    else
      rex.client.queue("pane.close")
    end
  end,
}
rex.bind(P .. "backspace", "close_pane_or_tab")
-- con ctrl todavía apretado: tmux lo trata igual que backspace, Rex no
rex.bind(P .. "ctrl+backspace", "close_pane_or_tab")

-- panes
-- prefix + ! saca el pane a una tab propia (break-pane de tmux)
rex.bind(P .. "shift+[Digit1]", "pane.move_to_new_tab")
rex.bind(P .. "m", "pane.zoom")
rex.bind(P .. "[Equal]", "pane.balance")
rex.bind(P .. "[BracketLeft]", "pane.copy_mode.enter")

-- tabs: n/p, mover con , y ., ir a la N
rex.bind(P .. "n", "client.tab.next")
rex.bind(P .. "p", "client.tab.previous")
rex.bind(P .. "[Comma]", "client.tab.move.backward")
rex.bind(P .. "[Period]", "client.tab.move.forward")
for i = 1, 9 do
  rex.bind(P .. i, "client.tab.goto", { index = i })
end

-- buscador de tabs (prefix + f), como pane-finder.sh de tmux: lista flotante con el número,
-- el nombre, el estado del agente y la carpeta; se filtra escribiendo y enter salta a la tab.
-- "Go to Anything" de Rex sigue en cmd+p. prefix + s cambia de sesión
local T = "com.superlogical.terminal"
local STATE = { -- prioridad: lo que necesita tu atención gana
  blocked = { 4, "■ pide permiso" },
  error   = { 3, "✕ error" },
  working = { 2, "⠋ trabajando" },
  done    = { 1, "○ te toca" },
  idle    = { 1, "○ te toca" },
}
local function tab_status(w)
  local best
  for _, l in ipairs(w.layers or {}) do
    for _, b in ipairs(l.blocks or {}) do
      local ps = rex.block.call(T, "program_status", { block_id = b.block_id })
      for _, r in ipairs(ps and ps.records or {}) do
        local s = STATE[r.state or ""]
        if s and (not best or s[1] > best[1]) then best = s end
      end
    end
  end
  return best
end
rex.action{
  name = "tab_finder",
  title = "Buscar tab",
  run = function(ctx)
    local view = rex.session.view{}
    local items = {}
    for i, w in ipairs(view and view.windows or {}) do
      local fb = w.focused_block_id
      local t = fb and rex.block.call(T, "title", { block_id = fb }) or {}
      -- quita el "✳ " de Claude y el spinner braille del título (por bytes: Lua 5.1 no entiende UTF-8)
      local name = (t.title or w.label or ""):gsub("^\226\156\179%s*", ""):gsub("^\226[\160-\163][\128-\191]%s*", "")
      local pwd = fb and rex.block.call(T, "pwd", { block_id = fb }) or {}
      local dir = (pwd.pwd or ""):gsub("^file://[^/]*", ""):gsub("^" .. os.getenv("HOME"), "~")
      local st = tab_status(w)
      items[#items + 1] = {
        id = tostring(i),
        title = i .. "  " .. name,
        subtitle = dir,
        icon = st and "code" or "terminal",
        detail = (w.window_id == view.active_window_id and "actual  " or "") .. (st and st[2] or ""),
      }
    end
    -- rex.ui.pick va directo, nunca dentro de pcall: dentro de pcall la lista no se muestra y la
    -- acción queda colgada sin error
    local id = rex.ui.pick{ title = "Buscar tab", placeholder = "Filtrar por nombre o carpeta", items = items }
    -- salta con la misma acción de la app que prefix + N. rex.session.focus_window cambia la tab
    -- activa en el servidor, pero la app conectada no la sigue
    if type(id) == "string" then rex.client.queue("client.tab.goto", { index = tonumber(id) }) end
  end,
}
-- Probado y descartado: tab / shift+tab para moverse en la lista con un modo de teclas.
-- rex.client.perform no existe en las acciones del config, y encadenar con queue una acción
-- propia después de client.mode.enter no la corre. En la lista se usan las flechas
rex.bind(P .. "f", "tab_finder")
rex.bind(P .. "s", "session.switch")
-- panel de actividad de agentes (trabajando / bloqueado / listo)
rex.bind(P .. "a", "client.sidebar.activity.toggle")

-- resize: prefix + h/j/k/l redimensiona y deja activo el modo resize, así h/j/k/l
-- siguen redimensionando (como el `bind -r` de tmux). Escape o enter para salir.
rex.mode("resize", { exclusive = true })
local dirs = { h = "left", j = "down", k = "up", l = "right" }
for key, dir in pairs(dirs) do
  rex.action{
    name = "resize_" .. dir,
    title = "Resize " .. dir .. " (modo resize)",
    run = function()
      rex.client.queue("pane.resize", { direction = dir })
      rex.client.queue("client.mode.enter", { name = "resize" })
    end,
  }
  rex.bind(P .. key, "resize_" .. dir)
  rex.bind("resize/" .. key, "pane.resize", { direction = dir })
end
rex.bind("resize/enter", "client.mode.exit")

-- modo repeat (bind -r de tmux): ctrl+a ctrl+r entra, enter o escape salen
rex.mode("repeat", { exclusive = true })
rex.bind(P .. "ctrl+r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")
for key, dir in pairs(dirs) do
  rex.bind("repeat/" .. key, "pane.resize", { amount = 5, direction = dir })
end
rex.bind("repeat/m", "pane.zoom")

-- ctrl+h/j/k/l a la vim-tmux-navigator: si el pane corre nvim, la tecla le llega a nvim
-- (que mueve entre sus splits); si no, Rex mueve el foco al pane vecino.
-- Límite: desde el borde de nvim no salta al pane de Rex (eso lo haría el plugin con tmux).
local terminal = "com.superlogical.terminal"
local function in_vim(block_id)
  local p = rex.block.call(terminal, "process", { block_id = block_id })
  local name = p and p.foreground and p.foreground.name or ""
  return name:match("^n?vim") ~= nil
end
for key, dir in pairs(dirs) do
  rex.bind("ctrl+" .. key, function(ctx)
    if ctx.block_id and in_vim(ctx.block_id) then
      return false -- la tecla sigue hacia nvim
    end
    rex.session.focus_direction{ direction = dir }
    return true
  end)
end

-- kitty (kitty_mod = cmd+shift)
rex.bind("shift+cmd+enter", "pane.split.auto")    -- launch --cwd=current
rex.bind("shift+cmd+q", "close_pane_or_tab")      -- close_window (cierra la tab si era el último)
-- new_os_window_with_cwd: shift+cmd+n ya abre ventana nueva en Rex (default)

-- cmd+k limpia la terminal, como en kitty/iTerm (el selector de sesiones queda en prefix + s)
rex.bind("cmd+k", "com.superlogical.terminal.clear")

-- Apariencia como kitty: correr una vez desde la paleta (cmd+shift+p) "Aplicar setup de kitty".
-- Son ajustes del cliente (la app), no del servidor, por eso no van con rex.set.
rex.action{
  name = "kitty_look",
  title = "Aplicar setup de kitty (tema, fuente, teclado)",
  run = function()
    local theme = os.getenv("HOME") .. "/.config/rex/themes/gruvbox-material-dark"
    rex.client.queue("client.theme.import", { path = theme })
    rex.client.queue("client.setting.terminal.typography.font", { value = "Hack Nerd Font Mono" })
    rex.client.queue("client.setting.terminal.typography.size", { value = 16 })
    rex.client.queue("client.setting.terminal.keyboard.option", { value = "right_sends_alt" })
    rex.client.queue("client.setting.terminal.cursor.style", { value = "block" })
    rex.client.queue("client.setting.terminal.advanced_fonts.ligatures", { value = false })
    -- íconos de tabs en gris: el de Claude en color (fondo naranjo) llama mucho la atención
    rex.client.queue("client.setting.interface.tabs.color", { value = "never" })
    -- cerrar sin confirmación, como en tmux (session.undo_close reabre lo cerrado)
    rex.client.queue("client.setting.interface.undo_close.confirm", { value = "never" })
  end,
}
