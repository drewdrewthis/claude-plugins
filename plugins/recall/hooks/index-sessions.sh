#!/bin/bash
# SessionEnd hook, sole responsibility: incrementally refresh the session search
# index so /recall's first search is warm. <0.1s when nothing changed (mtime
# check), but a cold rebuild over many large logs can take an hour.
#
# PLUGIN ADAPTATION: script path resolves via ${CLAUDE_PLUGIN_ROOT} instead of
# the codex-absolute ~/.claude/scripts/, so the bundled indexer is the one that
# runs. Backgrounded and fully silenced — a hook that blocks or fails loudly at
# session end would surface an error the user cannot act on (ADR-001: hooks fail
# open). The index is rebuilt on demand by /recall anyway, so a miss here costs
# latency, never correctness.
# setsid puts the build in its own session/process group, detached from the
# hook's — so when Claude Code reaps the hook's process group at SessionEnd,
# the still-running indexer is not killed along with it.
# One build at a time, at the lowest CPU and disk priority. Every session end
# runs this hook, so on a busy machine many builds used to start at once, each
# reading every session log; on one host three ran together for over an hour
# and starved the other sessions of disk. `flock -n` skips this run when a build
# already holds the lock (the next session end catches up); nice/ionice keep the
# one that runs out of everyone else's way. Either tool missing: run as before.
# The lock sits beside the index, found the way the indexer finds it: a leading
# ~ expanded, and the folder made first (flock can't create it, get_db() would).
db="${SESSION_INDEX_DB:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}/sessions.db}"
case "$db" in \~ | \~/*) db="$HOME${db:1}" ;; esac
mkdir -p "$(dirname "$db")" 2>/dev/null
# Several accounts can link their sessions.db to one real index; the lock belongs
# to that file, or each account would hold its own lock on the same index.
real="$(readlink -f "$db" 2>/dev/null)" && [ -n "$real" ] && db="$real"
lock="$db.build.lock"
run=(python3 "${CLAUDE_PLUGIN_ROOT}/scripts/session-index.py" build)
# -t: where the sandbox refuses an I/O priority, build anyway.
command -v ionice >/dev/null 2>&1 && run=(ionice -c3 -t "${run[@]}")
command -v nice >/dev/null 2>&1 && run=(nice -n 19 "${run[@]}")
command -v flock >/dev/null 2>&1 && run=(flock -n "$lock" "${run[@]}")
setsid "${run[@]}" >/dev/null 2>&1 &
