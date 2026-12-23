import type { Register } from 'claude-code'

// --- shell highlighting for Bash rows, mirroring nvim's gruvbox-material bash treesitter ---
type Tok = { text: string; color?: string; bold?: boolean; italic?: boolean }

const KEYWORDS = new Set([
  'if', 'then', 'else', 'elif', 'fi', 'for', 'while', 'until', 'do', 'done', 'case', 'esac',
  'in', 'function', 'select', 'time', 'export', 'local', 'return', 'sudo', 'exec', 'source',
])
const MAX_LINES = 4

const tokenize = (src: string): Tok[] => {
  const out: Tok[] = []
  let i = 0
  let atCommand = true // next word is a command name
  const push = (text: string, style: Omit<Tok, 'text'> = {}) => out.push({ text, ...style })
  while (i < src.length) {
    const c = src[i]!
    const rest = src.slice(i)
    if (c === '#' && (i === 0 || /\s/.test(src[i - 1]!))) {
      const end = src.indexOf('\n', i)
      const stop = end === -1 ? src.length : end
      push(src.slice(i, stop), { color: 'inactive', italic: true })
      i = stop
      continue
    }
    if (c === '\n') { push(c); i++; atCommand = true; continue }
    if (/\s/.test(c)) {
      const m = rest.match(/^[ \t]+/)![0]
      push(m); i += m.length; continue
    }
    const op = rest.match(/^(\|\||&&|;;|\|&|\||;|&|>>|<<<|<<|>&|<&|>|<|\(|\)|\{|\}|\\\n)/)
    if (op) {
      // brackets stay plain as in nvim's bash treesitter; real operators go orange
      push(op[0], /^[(){}]$/.test(op[0]) ? {} : { color: 'claude' })
      i += op[0].length
      if (!/^[<>]/.test(op[0])) atCommand = true
      continue
    }
    if (c === "'") {
      const end = src.indexOf("'", i + 1)
      const stop = end === -1 ? src.length : end + 1
      push(src.slice(i, stop), { color: 'remember' })
      i = stop; atCommand = false; continue
    }
    if (c === '"') {
      let j = i + 1
      while (j < src.length && src[j] !== '"') j += src[j] === '\\' ? 2 : 1
      push(src.slice(i, Math.min(j + 1, src.length)), { color: 'remember' })
      i = Math.min(j + 1, src.length); atCommand = false; continue
    }
    if (c === '$') {
      const v = rest.match(/^\$(\{[^}]*\}|\(\(?|[A-Za-z_][A-Za-z0-9_]*|[0-9@#?$!*-])/)
      if (v) {
        // nvim: the $ (and ${ }) is punctuation.special blue, the name plain text
        const body = v[0].slice(1)
        if (body.startsWith('{')) {
          push('${', { color: 'suggestion' }); push(body.slice(1, -1)); push('}', { color: 'suggestion' })
        } else if (body.startsWith('(')) {
          push('$', { color: 'suggestion' }); push(body)
        } else {
          push('$', { color: 'suggestion' }); push(body)
        }
        i += v[0].length
        if (v[0].startsWith('$(')) atCommand = true
        continue
      }
    }
    const word = rest.match(/^[^\s|&;<>(){}'"$#]+(#[^\s|&;<>(){}'"$]*)?/)?.[0] ?? c
    if (atCommand && /^[A-Za-z_][A-Za-z0-9_]*=/.test(word)) {
      push(word) // VAR=value prefix keeps the command slot open
    } else if (KEYWORDS.has(word)) {
      push(word, { color: 'error' })
      atCommand = word !== 'in'
    } else if (atCommand) {
      push(word, { color: 'success' })
      atCommand = false
    } else if (/^\d+$/.test(word)) {
      push(word, { color: 'permission' })
    } else {
      push(word)
    }
    i += word.length
  }
  return out
}

export const register: Register = on => {
  // Groups of Bash (plus reads/searches) unfold, so every command shows as its own row.
  on('ui.render', { component: 'ToolGroup', plugin: '*' }, async ($, e, next) => {
    const props = e.props as { calls: ReadonlyArray<{ tool: string }>; isExpanded: boolean }
    // only groups of light calls: one heavy call (Chrome, MCP, agents) would unfold its whole input
    const LIGHT = new Set(['Bash', 'Read', 'Grep', 'Glob'])
    const isBashGroup = props.calls.some(c => c.tool === 'Bash') && props.calls.every(c => LIGHT.has(c.tool))
    if (props.isExpanded || !isBashGroup) return next(e)
    return next({ ...e, props: { ...e.props, isExpanded: true } } as typeof e)
  })

  // render hooks hear only their own plugin's drawings by default: '*' reaches the engine's rows
  on('ui.render', { component: 'ToolUse', plugin: '*' }, async ($, e, next) => {
    const props = e.props as { tool: string; input: unknown; isRunning: boolean; isErrored: boolean; isExpanded?: boolean }
    const command = (props.input as { command?: unknown } | undefined)?.command
    if (props.tool !== 'Bash' || typeof command !== 'string') return next(e)

    const { Box, Text } = $.ui.resolve(e)
    // the card spans the transcript up to the side pane; long commands break at operators
    const width = Math.max(30, (e.viewport?.columns ?? 100) - 4)
    const inner = width - 4 // "│ " + content + " │"

    // tokens -> logical lines (source newlines), then break long lines after top-level operators
    const logical: Tok[][] = [[]]
    for (const t of tokenize(command.replace(/\s+$/, ''))) {
      t.text.split('\n').forEach((part, k) => {
        if (k > 0) logical.push([])
        if (part) logical[logical.length - 1]!.push({ ...t, text: part })
      })
    }
    const len = (row: Tok[]) => row.reduce((n, t) => n + t.text.length, 0)
    const BREAK_AFTER = new Set(['&&', '||', ';', '|'])
    const lines: Tok[][] = []
    for (const row of logical) {
      if (len(row) <= inner) { lines.push(row); continue }
      let cur: Tok[] = []
      for (const t of row) {
        if (cur.length === 0 && !t.text.trim()) continue // no leading blanks on a broken line
        cur.push(t)
        if (t.color === 'claude' && BREAK_AFTER.has(t.text)) { lines.push(cur); cur = [{ text: '  ' }] }
      }
      if (cur.some(t => t.text.trim())) lines.push(cur)
    }
    // hard-wrap anything still wider than the card
    const rows: Tok[][] = []
    for (const line of lines) {
      let cur: Tok[] = []
      let used = 0
      for (const t of line) {
        let text = t.text
        while (used + text.length > inner) {
          const room = inner - used
          if (room > 0) cur.push({ ...t, text: text.slice(0, room) })
          rows.push(cur); cur = [{ text: '  ' }]; used = 2
          text = text.slice(Math.max(room, 0))
        }
        if (text) { cur.push({ ...t, text }); used += text.length }
      }
      rows.push(cur)
    }
    const limit = props.isExpanded ? rows.length : 8
    const shown = rows.slice(0, limit)
    if (rows.length > limit) shown.push([{ text: `… +${rows.length - limit} líneas (ctrl+o)`, color: 'inactive' }])

    const status = props.isRunning ? 'warning' : props.isErrored ? 'error' : 'success'
    const label = props.isRunning ? ' Bash · corriendo… ' : ' Bash '
    const top = '╭─' + label + '─'.repeat(Math.max(0, width - 3 - label.length)) + '╮'
    const pad = (row: Tok[]) => ' '.repeat(Math.max(0, inner - len(row)))
    return (
      <Box flexDirection="row">
        <Text color={status}>● </Text>
        <Box flexDirection="column" width={width}>
          <Text color="inactive">{top}</Text>
          {shown.map(row => (
            <Text>
              <Text color="inactive">│ </Text>
              {row.map(t => <Text color={t.color} italic={t.italic}>{t.text}</Text>)}
              {pad(row)}
              <Text color="inactive"> │</Text>
            </Text>
          ))}
          <Text color="inactive">{'╰' + '─'.repeat(width - 2) + '╯'}</Text>
        </Box>
      </Box>
    )
  })
}
