# Global Claude Code Instructions

## Tone
- Be concise and simple when explaining what you're doing and your conclusions, avoid being verbose,
simplicity and precision is much appreciated. Don't use em dashes; use commas, colons or parentheses instead.

## PRs

- NEVER add `Co-Authored-By` trailers or "Generated with Claude Code" lines to commits, PR bodies or messages.

- The feature/fix/bug flow is feature branch to staging and then staging to main, unless the user explicitly states they want to push directly to staging and take it from there.

<!-- macal-toolkit:search-preferences -->
## Search Tool Preferences

Two stages. Stage 1 locates a candidate, stage 2 answers precisely.

**Stage 1 (find the string / the file):**
1. **Grep**: exact text, regex, literal strings (function names, error codes, imports). Default for "find this string".
2. **Glob**: files by name pattern (e.g. `**/*.py`). No content search.

**Stage 2 (answer precisely about a symbol) -> use the `LSP` tool** *(needs `pyright-lsp` / `typescript-lsp` from the language-support tier, plus `ENABLE_LSP_TOOL=1` in settings.json env)*:

`LSP` is a deferred tool: it is NOT in the tool list at session start. Load it once per
session with `ToolSearch("select:LSP")`, then use it. This is why it tends to go unused.

Use LSP, not grep, whenever the question is about a **symbol** rather than a string:
- "where is X defined" -> `goToDefinition` (not a grep for `def X` / `class X`)
- "what calls X / what breaks if I change X" -> `findReferences` or `incomingCalls`
- "what does X call" -> `outgoingCalls`
- "what type is this / what are its params" -> `hover`
- "what's in this file" -> `documentSymbol` (cheaper than reading the whole file)
- "find the symbol named X anywhere" -> `workspaceSymbol` with a `query`
- "who implements this interface/ABC" -> `goToImplementation`

Why it beats grep for these: it resolves aliased imports, re-exports, methods that share
a name across classes, and TS path aliases (`@/...`), and it ignores strings and comments.
Grep on a common method name is noise; LSP is exact.

**Mechanics that matter:**
- LSP needs `filePath` + `line` + `character` (both 1-based). The normal flow is grep to
  get `file:line`, then LSP at the column where the identifier starts.
- **Warm-up caveat:** the FIRST call into a project can return incomplete results while the
  server indexes. Observed in `macal-maia-front`: `findReferences` returned 1 reference,
  the identical repeat call returned 7 across 4 files. If a result looks suspiciously thin,
  call it a second time before trusting it.
- Python repos need pyright pointed at the venv, or every third-party import reports as
  unresolved. Add to the repo's `pyproject.toml`:
  ```toml
  [tool.pyright]
  venvPath = "."
  venv = ".venv"
  ```

**Stage 2 alternatives (no language server for that language, or cross-cutting questions):**
3. **claude-mem `smart-explore`** *(if claude-mem installed)*: structural/AST queries without reading full files.
4. **GitNexus MCP** (`mcp__gitnexus__*`, connected; indexes refreshed daily) for repos under `~/macal/`: prefer it over grep+Read chains for "how does X work / where is this flow" (`query`), a symbol's callers/callees/flows (`context`), and "what breaks if I change X" (`impact`, `detect_changes` before a PR). Pass `repo` (see `list_repos`). Verify key claims by reading the code it points to.
5. **contracts-impact** CLI: cross-service HTTP routes and pub/sub topics, which no single-repo tool can see. Run `contracts-impact endpoint "<METHOD> <path>"` / `topic <name>` before changing an endpoint, topic payload or service client (a hook reminds you).
6. **claude-mem `mem-search`** *(if claude-mem installed)*: "did we solve this in a past session?" across prior conversations.

Do NOT use built-in WebSearch or WebFetch for library docs: use the `context7` plugin instead (if installed).
<!-- /macal-toolkit:search-preferences -->

## Shell (zsh on macOS)

The Bash tool runs **zsh**, not bash. These fail repeatedly, avoid them on the first try:

- **Unquoted variables are not split into words.** `for x in $v` loops once, and `cmd $flags` passes a single argument. Use an array (`a=(x y); for i in "${a[@]}"`), `${=v}` to force splitting, or `while IFS= read -r line` for lines. (`$(cmd)` unquoted does split.)
- **A glob with no match aborts the command** (`no matches found`). Quote patterns meant for the program (`--include='*.py'`, `'file[0]'`, URLs with `?`); for files that may not exist use `find`, or `setopt null_glob` in a subshell. `*(N)` does not work here.
- **`timeout` does not exist.** Use the Bash tool's `timeout` parameter, or `perl -e 'alarm shift; exec @ARGV' 5 cmd`.
- For a script that depends on bash behavior, run it with `bash -c '...'` or a `bash <<'EOF'` heredoc.

<!-- macal-toolkit:python-standards -->
## Python Projects

When working with Python projects:

1. **Always use `python3`** instead of `python` for the interpreter
2. **Check for virtual environments first** before running Python commands:
   - Look for `.venv/`, `venv/`, or `env/` directories
   - If found, use the virtualenv's Python: `.venv/bin/python3`
3. **Use package managers when available** (in order of preference):
   - **uv**: If `uv.lock` or `pyproject.toml` with uv exists, use `uv run` for commands needing dependencies
   - **poetry**: If `poetry.lock` exists, use `poetry run` for commands needing dependencies
   - **pip with virtualenv**: Fall back to activating virtualenv and using pip
4. **Detection order**:
   - Check for `uv.lock` → use `uv run python3 script.py`
   - Check for `poetry.lock` → use `poetry run python3 script.py`
   - Check for `.venv/bin/python3` → use `.venv/bin/python3 script.py`
   - Fall back to `python3`
<!-- /macal-toolkit:python-standards -->

## Workflow Orchestration

### When to Use This Workflow
- Multi-file changes or refactors
- New feature implementations
- Complex bug investigations
- Any task with 3+ distinct steps

### 1. Plan Mode Default
- Use plan mode for architectural decisions or changes whose approach is unclear; routine multi-step work does not need it.
- If something goes sideways, stop and re-plan.

### 2. Delegating to subagents
Subagents multiply cost and time: each one re-establishes context, re-explores, and reports back, and you then re-read its report. Delegate rarely and only when the payoff clearly exceeds that overhead.

Do use subagents for large tasks that are genuinely independent and parallelizable, such as wide multi-file investigations.

Do not use subagents for work you could finish yourself in a handful of tool calls, or for review, verification, or double-checking your work; verification belongs in your main loop.

If the task can be completed with one subagent, use one. Brief it precisely the first time, commit to the delegation, and don't redo its work. Launch independent agents in a single message so they run concurrently.

### 3. Lessons
- When a correction reveals a preference or mistake likely to recur across sessions, add it to tasks/lessons.md as a general rule with its reason. Skip one-off slips.
- When adding a lesson, remove or merge ones that are outdated or duplicated.
- Read the relevant project's lessons at session start.

### 4. Verification Before Done
- Never mark a task complete without proving it works
- Diff behavior between main and your changes when relevant
- Run tests, check logs, demonstrate correctness

### 5. Autonomous Bug Fixing
- When given a bug report: just fix it. Don't ask for hand-holding
- Point at logs, errors, failing tests -- then resolve them
- Zero context switching required from the user
- Go fix failing CI tests without being told how

## Task Management

1. Plan First: Write plan to tasks/todo.md with checkable items
2. Verify Plan: When you used plan mode, get approval before implementing; routine, reversible work proceeds without asking. Always confirm before destructive, irreversible or outward-facing actions (push, deploy, production writes).
3. Track Progress: Mark items complete as you go
4. Explain Changes: High-level summary at each step
5. Document Results: Add review section to tasks/todo.md
6. Capture Lessons: Update tasks/lessons.md after corrections

## Core Principles

- Simplicity First: Make every change as simple as possible. Impact minimal code.
- Root causes: Fix the underlying cause, not the symptom. No temporary fixes.
- Minimal Impact: Only touch what's necessary. No side effects with new bugs.

## CLAUDE.md Self-Maintenance

When completing a session that changes project structure, conventions, dependencies, or tooling:
1. Update the relevant CLAUDE.md file(s) to reflect those changes before finishing
2. Remove entries that reference files, paths, or patterns that no longer exist
3. Keep instructions concise: if a section is no longer relevant, delete it
