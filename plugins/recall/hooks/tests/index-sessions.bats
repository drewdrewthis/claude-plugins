#!/usr/bin/env bats
# Tests for hooks/index-sessions.sh — the SessionEnd indexer refresh.
#
# Upstream this hook lived in the codex, hardcoded ~/.claude/scripts/, and was
# never registered in settings.json, so it had never fired once. These tests pin
# the two properties that made it dead weight there: it must invoke the BUNDLED
# script (via CLAUDE_PLUGIN_ROOT, not an absolute codex path), and it must be
# declared for a real event in hooks.json.
#
# The hook backgrounds its work and silences all output by design (ADR-001:
# hooks fail open), so the observable contract is "the index advances", not an
# exit code — a hook asserted on $? would pass while indexing nothing.
#
# Run: bats hooks/tests/index-sessions.bats

setup() {
  PLUGIN_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  HOOK="$PLUGIN_ROOT/hooks/index-sessions.sh"
  FIX="$(mktemp -d)"
  export CLAUDE_PLUGIN_ROOT="$PLUGIN_ROOT"
  export SESSION_INDEX_PROJECTS="$FIX/projects"
  export SESSION_INDEX_DB="$FIX/sessions.db"
  mkdir -p "$SESSION_INDEX_PROJECTS/-home-me-proj"
}

teardown() {
  [ -n "${FIX:-}" ] && rm -rf "$FIX"
}

# Block until the index holds $1 rows, or fail after ~5s. The hook detaches its
# work with `&` and then exits, so the indexer is orphaned from this shell —
# `wait` returns immediately and has nothing to wait on. Polling is the only
# honest way to observe a deliberately-backgrounded hook; a bare assert right
# after the call passes or fails on scheduler luck.
await_rows() {
  local want="$1" i
  for i in $(seq 1 50); do
    [ "$(count_rows)" -eq "$want" ] && return 0
    sleep 0.1
  done
  echo "index never reached $want rows (last: $(count_rows))" >&2
  return 1
}

LOCK() { echo "$SESSION_INDEX_DB.build.lock"; }

# The hook skips a run while another build holds the lock, so a test that runs
# it twice must let the first build exit before the second call.
await_unlocked() {
  local i
  for i in $(seq 1 50); do
    flock -n "$(LOCK)" true 2>/dev/null && return 0
    sleep 0.1
  done
  echo "build lock never freed" >&2
  return 1
}

# A plugin root whose "build" logs one line per run and then sleeps, so tests
# can see how many builds started and whether one is still running.
fake_root() {
  FAKE="$FIX/fake"
  mkdir -p "$FAKE/scripts" "$FAKE/hooks"
  cp "$HOOK" "$FAKE/hooks/"
  cat > "$FAKE/scripts/session-index.py" <<PY
import os, time
with open("$FIX/runs", "a") as f:
    f.write("%d %d\\n" % (os.getpid(), os.nice(0)))
time.sleep(float(os.environ.get("FAKE_SLEEP", "2")))
PY
  export CLAUDE_PLUGIN_ROOT="$FAKE"
}

runs() { [ -f "$FIX/runs" ] && wc -l < "$FIX/runs" || echo 0; }

await_runs() {
  local want="$1" i
  for i in $(seq 1 50); do
    [ "$(runs)" -eq "$want" ] && return 0
    sleep 0.1
  done
  echo "expected $want builds, saw $(runs)" >&2
  return 1
}

count_rows() {
  python3 -c "
import sqlite3, sys
try:
    print(sqlite3.connect('$SESSION_INDEX_DB').execute('select count(*) from sessions').fetchone()[0])
except sqlite3.OperationalError:
    print(0)"
}

write_session() {
  python3 -c "
import json
with open('$SESSION_INDEX_PROJECTS/-home-me-proj/$1.jsonl', 'w') as f:
    f.write(json.dumps({'type': 'user', 'message': {'content': '$2'}}) + '\n')"
}

@test "the hook resolves the bundled script, not an absolute codex path" {
  grep -q 'CLAUDE_PLUGIN_ROOT' "$HOOK"
  ! grep -q '~/.claude/scripts' "$HOOK"
  ! grep -q '/home/' "$HOOK"
}

@test "the script the hook points at actually exists" {
  # Resolve the path OUT of the hook rather than asserting a path the test
  # already knows: `claude plugin validate` never stats a hook's target, so a
  # hook referencing a missing script ships green unless something checks here.
  local ref
  ref="$(grep -oE '\$\{CLAUDE_PLUGIN_ROOT\}/[^"]+\.py' "$HOOK")"
  [ -n "$ref" ]
  [ -f "${ref/\$\{CLAUDE_PLUGIN_ROOT\}/$PLUGIN_ROOT}" ]
}

@test "every script path SKILL.md invokes resolves to a real file" {
  # Same contract as the hook test above, applied to the skill: resolve the path
  # OUT of the artifact rather than asserting one the test already knows. The
  # script moved from ${CLAUDE_SKILL_DIR}/scripts to plugin root so the skill and
  # the hook share one copy; nothing but this would catch a stale reference.
  local ref found=0
  while read -r ref; do
    found=1
    [ -f "${ref/\$\{CLAUDE_PLUGIN_ROOT\}/$PLUGIN_ROOT}" ]
  done < <(grep -oE '\$\{CLAUDE_PLUGIN_ROOT\}/[^ "]+\.py' "$PLUGIN_ROOT/skills/recall/SKILL.md" | sort -u)
  [ "$found" -eq 1 ]
  # The old skill-relative form must not survive the move.
  ! grep -q 'CLAUDE_SKILL_DIR' "$PLUGIN_ROOT/skills/recall/SKILL.md"
}

@test "hooks.json declares the hook for SessionEnd" {
  run python3 -c "
import json
h = json.load(open('$PLUGIN_ROOT/hooks/hooks.json'))['hooks']
assert list(h) == ['SessionEnd'], list(h)
cmd = h['SessionEnd'][0]['hooks'][0]['command']
assert 'index-sessions.sh' in cmd, cmd
assert 'CLAUDE_PLUGIN_ROOT' in cmd, cmd
print('ok')"
  [ "$status" -eq 0 ]
}

@test "running the hook advances the index" {
  write_session "aaa" "a first conversation worth indexing here"
  [ "$(count_rows)" -eq 0 ]
  bash "$HOOK"
  await_rows 1
}

@test "the hook picks up a transcript added after the first run" {
  write_session "aaa" "a first conversation worth indexing here"
  bash "$HOOK"
  await_rows 1
  await_unlocked
  write_session "bbb" "a second conversation worth indexing here"
  bash "$HOOK"
  await_rows 2
}

@test "the hook stays silent and fails open when the index path is unwritable" {
  export SESSION_INDEX_DB="/proc/nonexistent/sessions.db"
  run bash "$HOOK"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "a second hook run while a build is going starts no second build" {
  fake_root
  bash "$FAKE/hooks/index-sessions.sh"
  await_runs 1
  bash "$FAKE/hooks/index-sessions.sh"
  bash "$FAKE/hooks/index-sessions.sh"
  # The hook returns before its detached run tries the lock, so judge only
  # after the first build has ended: a contender that got in would be counted
  # by then, and one that found the lock taken has long gone.
  await_unlocked
  sleep 0.5
  [ "$(runs)" -eq 1 ]
}

@test "a lock path with a leading ~ is expanded like the indexer does" {
  fake_root
  export HOME="$FIX/home"
  export SESSION_INDEX_DB="~/idx/sessions.db"
  bash "$FAKE/hooks/index-sessions.sh"
  await_runs 1
  [ -f "$FIX/home/idx/sessions.db.build.lock" ]
  [ ! -e "~" ]
}

@test "the hook builds when the index folder does not exist yet" {
  fake_root
  export SESSION_INDEX_DB="$FIX/not/yet/sessions.db"
  bash "$FAKE/hooks/index-sessions.sh"
  await_runs 1
}

@test "once the build ends, the next hook run builds again" {
  fake_root
  export FAKE_SLEEP=0.2
  bash "$FAKE/hooks/index-sessions.sh"
  await_runs 1
  await_unlocked
  bash "$FAKE/hooks/index-sessions.sh"
  await_runs 2
}

@test "a build killed with SIGKILL leaves no lock that blocks the next one" {
  fake_root
  export FAKE_SLEEP=30
  bash "$FAKE/hooks/index-sessions.sh"
  await_runs 1
  kill -9 "$(cut -d' ' -f1 "$FIX/runs")"
  await_unlocked
  export FAKE_SLEEP=0.2
  bash "$FAKE/hooks/index-sessions.sh"
  await_runs 2
}

@test "the build runs at the lowest CPU priority" {
  command -v nice >/dev/null || skip "no nice"
  fake_root
  export FAKE_SLEEP=0.2
  bash "$FAKE/hooks/index-sessions.sh"
  await_runs 1
  [ "$(cut -d' ' -f2 "$FIX/runs")" -eq 19 ]
}

@test "two account folders that link to one index share one lock" {
  # Each account has its own config dir, and its sessions.db is a symlink to the
  # one real index. A lock named after the link would give every account its own.
  fake_root
  local real="$FIX/sessions.db"
  : > "$real"
  mkdir -p "$FIX/account-a" "$FIX/account-b"
  ln -s "$real" "$FIX/account-a/sessions.db"
  ln -s "$real" "$FIX/account-b/sessions.db"
  SESSION_INDEX_DB="$FIX/account-a/sessions.db" bash "$FAKE/hooks/index-sessions.sh"
  await_runs 1
  SESSION_INDEX_DB="$FIX/account-b/sessions.db" bash "$FAKE/hooks/index-sessions.sh"
  # Longer than the first build (2 s): a second one that got in has logged by then.
  sleep 2.5
  [ "$(runs)" -eq 1 ]
  [ -f "$real.build.lock" ]
}
