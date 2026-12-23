#!/bin/zsh
# Nightly GitNexus reindex of every repo in ~/.gitnexus/registry.json whose HEAD moved.
# Keeps repo working trees clean: removes .claude/skills/gitnexus if analyze created it.
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
LOG="$HOME/.claude/metrics/gitnexus-reindex.log"
echo "=== $(date '+%F %T')" >> "$LOG"
python3 -c "import json,os;[print(r['path'],r['lastCommit'],int((r.get('stats') or {}).get('embeddings',0))>0) for r in json.load(open(os.path.expanduser('~/.gitnexus/registry.json')))]" |
while read -r repo last emb; do
  [ -d "$repo/.git" ] || [ -f "$repo/.git" ] || { echo "skip (no git) $repo" >> "$LOG"; continue; }
  head=$(git -C "$repo" rev-parse HEAD 2>/dev/null)
  if [ "$head" = "$last" ]; then echo "up-to-date $repo" >> "$LOG"; continue; fi
  had_skills=0; [ -e "$repo/.claude/skills/gitnexus" ] && had_skills=1
  flags=(--skip-agents-md); [ "$emb" = "True" ] && flags+=(--embeddings)
  start=$(date +%s)
  (cd "$repo" && gitnexus analyze "${flags[@]}" >/dev/null 2>&1)
  new=$(python3 -c "import json,os,sys;print(next((r['lastCommit'] for r in json.load(open(os.path.expanduser('~/.gitnexus/registry.json'))) if r['path']==sys.argv[1]),''))" "$repo")
  [ $had_skills -eq 0 ] && rm -rf "$repo/.claude/skills/gitnexus"
  if [ "$new" = "$head" ]; then echo "reindexed $repo ${last:0:8}->${head:0:8} $(( $(date +%s)-start ))s" >> "$LOG"
  else echo "FAILED $repo (registry ${new:0:8}, HEAD ${head:0:8})" >> "$LOG"; fi
done
