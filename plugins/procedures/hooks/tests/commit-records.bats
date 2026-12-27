#!/usr/bin/env bats
# Tests for scripts/commit-records.sh — the deterministic admissibility gate.
# PLUGIN ADAPTATION: no upstream counterpart — tests for new librarian commit-gate machinery.
# One case per testable AC (AC1–AC9, AC13–AC24). Each builds a tmp git root as
# a fixture (records/ tree) so the live corpus is never touched. Push is skipped
# with COMMIT_RECORDS_NO_PUSH=1 except AC15/AC21/AC22, which use a real bare remote.
# Run: bats hooks/tests/commit-records.bats

load helpers/common

# setup — fresh tmp fixture: an isolated state dir plus a git root with a
# committed anchor record ($ROOT). Runs before every test.
setup() {
  git_fixture_env
  GATE="$BATS_TEST_DIRNAME/../../scripts/commit-records.sh"
  FIX="$(mktemp -d)"
  export PROCEDURES_STATE_DIR="$FIX/state"
  QUEUE="$PROCEDURES_STATE_DIR/grooming-queue.md"
  ROOT="$FIX/root"
  _init_root "$ROOT"
  # The gate refuses a --root that is not $CODEX_ROOT; the default fixture pins it.
  export CODEX_ROOT="$ROOT"
}
# teardown — remove the tmp fixture tree. Runs after every test.
teardown() { rm -rf "$FIX"; }

# _init_root <dir> — git repo with a committed valid anchor record. Global git
# hooks are disabled (core.hooksPath) so an ambient pre-commit cannot interfere.
_init_root() {
  local d="$1"
  mkdir -p "$d/records/failure-modes" "$d/records/decisions"
  git -C "$d" init -q -b main
  git -C "$d" config user.email t@t.com
  git -C "$d" config user.name t
  git -C "$d" config commit.gpgsign false
  git -C "$d" config core.hooksPath /dev/null
  _fm "$d/records/failure-modes/anchor.md" fm.anchor
  git -C "$d" add -A
  git -C "$d" commit -qm anchor
}

# _fm <path> <id> [mistake-body] — a canonical valid failure-mode record whose
# slug matches its filename (so normalize does not rename it).
_fm() {
  cat > "$1" <<EOF
---
id: $2
kind: failure-mode
date: 2026-09-05
keywords: [quokka]
links: {}
status: active
description: a clean baseline failure-mode record for the gate fixture here now.
---
# rec

## Mistake
${3:-x}

## Correct
y
EOF
}

# _run_gate <args…> — run the gate with push skipped (COMMIT_RECORDS_NO_PUSH=1),
# with CODEX_ROOT pinned to the --root it is given (the gate requires a match).
_run_gate() {  # COMMIT_RECORDS_NO_PUSH by default
  local a r="$CODEX_ROOT" prev=""
  for a in "$@"; do [ "$prev" = --root ] && r="$a"; prev="$a"; done
  CODEX_ROOT="$r" COMMIT_RECORDS_NO_PUSH=1 run bash "$GATE" "$@"
}

# _commit_count — number of commits on HEAD in $ROOT.
_commit_count() { git -C "$ROOT" rev-list --count HEAD; }

# _remote_fixture <remote-rel-path> <remote-id> — build a bare remote plus a
# clone A whose pre-push hook, on the FIRST push only, advances the remote by
# committing a record at <remote-rel-path> with id <remote-id>, then exits 0 so
# git rejects A's push as non-fast-forward. Sets REMOTE, A, HK for the caller.
_remote_fixture() {
  local rpath="$1" rid="$2"
  REMOTE="$FIX/remote.git"; git init -q --bare -b main "$REMOTE"
  A="$FIX/A"; git clone -q "$REMOTE" "$A" 2>/dev/null
  git -C "$A" config user.email t@t.com; git -C "$A" config user.name t
  git -C "$A" config commit.gpgsign false
  HK="$FIX/hooks"; mkdir -p "$HK"; git -C "$A" config core.hooksPath "$HK"
  mkdir -p "$A/records/failure-modes"; _fm "$A/records/failure-modes/seed.md" fm.seed
  git -C "$A" add -A; git -C "$A" commit -qm seed; git -C "$A" push -qu origin main
  cat > "$HK/pre-push" <<EOF
#!/usr/bin/env bash
set -e
FLAG="$FIX/.pushed_once"
[ -f "\$FLAG" ] && exit 0
touch "\$FLAG"
C="$FIX/C"; rm -rf "\$C"; git clone -q "$REMOTE" "\$C"
git -C "\$C" config user.email t@t.com; git -C "\$C" config user.name t; git -C "\$C" config commit.gpgsign false
mkdir -p "\$C/$(dirname "$rpath")"
printf -- '---\nid: $rid\nkind: failure-mode\ndate: 2026-09-05\nkeywords: [k]\nlinks: {}\nstatus: active\ndescription: upstream record injected by the push-retry rebase fixture here now.\n---\n# rec\n## Mistake\nREMOTE\n## Correct\ny\n' > "\$C/$rpath"
git -C "\$C" add -A; git -C "\$C" commit -qm remote-add; git -C "\$C" push -q
exit 0
EOF
  chmod +x "$HK/pre-push"
}

# ---- AC1: malformed frontmatter blocks, no commit, actionable queue ----
@test "AC1: missing required key blocks, no commit, queue names record+root+check" {
  _fm "$ROOT/records/failure-modes/bad.md" fm.bad
  sed -i.bak '/^status:/d' "$ROOT/records/failure-modes/bad.md"; rm -f "$ROOT"/records/failure-modes/*.bak
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "records/failure-modes/bad.md .index" \
    --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [ "$(_commit_count)" -eq "$before" ]
  grep -q "bad.md" "$QUEUE"
  grep -q "root: $ROOT" "$QUEUE"
  grep -q "check:" "$QUEUE"
}

# ---- AC2: sanitization leak blocks; clean commits ----
@test "AC2: a leaking record blocks the commit" {
  _fm "$ROOT/records/failure-modes/leak.md" fm.leak
  printf 'path: /Users/alice/secret\n' >> "$ROOT/records/failure-modes/leak.md"
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "records/failure-modes/leak.md .index" \
    --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"BLOCK [sanitization]"* ]]
  [ "$(_commit_count)" -eq "$before" ]
}

# ---- AC3: duplicate id among the changed paths blocks ----
@test "AC3: two records sharing an id block the commit" {
  _fm "$ROOT/records/failure-modes/one.md" fm.one
  _fm "$ROOT/records/failure-modes/two.md" fm.one   # same id
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "records/failure-modes/one.md records/failure-modes/two.md .index" \
    --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"duplicate id"* ]]
  [ "$(_commit_count)" -eq "$before" ]
}

# ---- AC4: normalize canonicalizes a non-canonical record and is idempotent ----
@test "AC4: normalize rewrites non-canonical input and second pass is byte-identical" {
  # deliberately non-canonical: keys out of order, trailing ws, empty links,
  # filename slug not matching id.
  cat > "$ROOT/records/failure-modes/messy.md" <<'EOF'
---
status: active
kind: failure-mode
id: fm.tidy-slug
date: 2026-09-05
keywords: [k]
description: deliberately non-canonical frontmatter to prove normalize rewrites.
links:
---
# body
EOF
  git -C "$ROOT" add -A; git -C "$ROOT" commit -qm messy
  cp "$ROOT/records/failure-modes/messy.md" "$FIX/orig.md"
  # pass 1
  run bash "$GATE" --normalize --root "$ROOT" --paths "records/failure-modes/messy.md"
  [ "$status" -eq 0 ]
  # renamed to slug + canonical
  [ -f "$ROOT/records/failure-modes/tidy-slug.md" ]
  ! diff -q "$FIX/orig.md" "$ROOT/records/failure-modes/tidy-slug.md"   # NOT a no-op
  # first key line is id, links is {}, no trailing whitespace
  [ "$(sed -n '2p' "$ROOT/records/failure-modes/tidy-slug.md")" = "id: fm.tidy-slug" ]
  grep -q '^links: {}$' "$ROOT/records/failure-modes/tidy-slug.md"
  ! grep -nq '[[:space:]]$' "$ROOT/records/failure-modes/tidy-slug.md"
  # pass 2 is byte-identical
  cp "$ROOT/records/failure-modes/tidy-slug.md" "$FIX/pass1.md"
  run bash "$GATE" --normalize --root "$ROOT" --paths "records/failure-modes/tidy-slug.md"
  [ "$status" -eq 0 ]
  diff "$FIX/pass1.md" "$ROOT/records/failure-modes/tidy-slug.md"
}

# ---- AC5: structured reason and subject land in git history ----
@test "AC5: commit message carries subject and why/source/evidence trailers" {
  _fm "$ROOT/records/failure-modes/rec.md" fm.rec
  _run_gate --root "$ROOT" --paths "records/failure-modes/rec.md .index" \
    --what "1 failure-mode" --why "the trigger" --source "session S lines 1-9" --evidence "turn evidence"
  [ "$status" -eq 0 ]
  local msg; msg="$(git -C "$ROOT" log -1 --format=%B)"
  [[ "$msg" == "records($(basename "$ROOT")): 1 failure-mode"* ]]
  [[ "$msg" == *"why: the trigger"* ]]
  [[ "$msg" == *"source: session S lines 1-9"* ]]
  [[ "$msg" == *"evidence: turn evidence"* ]]
}

# ---- AC6: per-store validate.sh is invoked and can veto ----
@test "AC6: per-store validate.sh vetoes (exit1), passes (exit0), and is optional (absent)" {
  mkdir -p "$ROOT/scripts"
  # exit 1 -> blocked even though baseline passes
  printf '#!/usr/bin/env bash\nexit 1\n' > "$ROOT/scripts/validate.sh"; chmod +x "$ROOT/scripts/validate.sh"
  _fm "$ROOT/records/failure-modes/v.md" fm.v
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "records/failure-modes/v.md .index" --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"per-store-validate"* ]]
  [ "$(_commit_count)" -eq "$before" ]
  # exit 0 -> proceeds
  printf '#!/usr/bin/env bash\nexit 0\n' > "$ROOT/scripts/validate.sh"; chmod +x "$ROOT/scripts/validate.sh"
  _run_gate --root "$ROOT" --paths "records/failure-modes/v.md .index" --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  [ "$(_commit_count)" -eq "$((before + 1))" ]
  # absent -> baseline-only still commits
  rm -rf "$ROOT/scripts"
  _fm "$ROOT/records/failure-modes/v2.md" fm.v2
  _run_gate --root "$ROOT" --paths "records/failure-modes/v2.md .index" --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
}

# ---- AC7: one bad record aborts the batch; re-invoke with the clean one commits ----
@test "AC7: a leaking record in a batch aborts the whole root; re-invoke clean commits" {
  _fm "$ROOT/records/failure-modes/clean.md" fm.clean
  _fm "$ROOT/records/failure-modes/leaky.md" fm.leaky
  printf 'p: /Users/bob/x\n' >> "$ROOT/records/failure-modes/leaky.md"
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "records/failure-modes/clean.md records/failure-modes/leaky.md .index" \
    --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"leaky.md"* ]]
  [[ "$output" == *"re-invoke"* ]]
  [ "$(_commit_count)" -eq "$before" ]
  _run_gate --root "$ROOT" --paths "records/failure-modes/clean.md .index" \
    --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  [ "$(_commit_count)" -eq "$((before + 1))" ]
  git -C "$ROOT" show --stat HEAD | grep -q "clean.md"
}

# ---- AC8: langwatch namespace rule lives in the store validate.sh only ----
@test "AC8: bare-namespace id passes shared root but is vetoed by a langwatch validate.sh" {
  # shared root: no validate.sh, bare id commits
  _fm "$ROOT/records/failure-modes/bare.md" fm.bare
  _run_gate --root "$ROOT" --paths "records/failure-modes/bare.md .index" --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  # langwatch root: validate.sh enforces the .langwatch. namespace
  local LW="$FIX/lw"; _init_root "$LW"
  mkdir -p "$LW/scripts"
  cat > "$LW/scripts/validate.sh" <<'EOF'
#!/usr/bin/env bash
rc=0
for f in "$@"; do
  id=$(grep -m1 '^id:' "$f" | sed 's/^id:[[:space:]]*//')
  case "$id" in *.langwatch.*) ;; *) echo "not langwatch-namespaced: $f ($id)" >&2; rc=1 ;; esac
done
exit $rc
EOF
  chmod +x "$LW/scripts/validate.sh"
  _fm "$LW/records/failure-modes/bare.md" fm.bare
  PROCEDURES_STATE_DIR="$FIX/state" COMMIT_RECORDS_NO_PUSH=1 run env CODEX_ROOT="$LW" bash "$GATE" \
    --root "$LW" --paths "records/failure-modes/bare.md .index" --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"per-store-validate"* ]]
}

# ---- AC9: size guard, boundary exact ----
@test "AC9: 32768 bytes passes, 32769 bytes is rejected" {
  # Build a canonical record (normalize is a no-op) then pad to an exact size.
  # _pad_to <path> <id> <target-bytes> — canonical record padded to N bytes.
  _pad_to() {  # <path> <id> <target-bytes>
    _fm "$1" "$2"
    local cur need; cur=$(wc -c < "$1" | tr -d '[:space:]'); need=$(( $3 - cur - 1 ))
    { head -c "$need" </dev/zero | tr '\0' x; printf '\n'; } >> "$1"
  }
  _pad_to "$ROOT/records/failure-modes/ok.md" fm.ok 32768
  [ "$(wc -c < "$ROOT/records/failure-modes/ok.md" | tr -d '[:space:]')" -eq 32768 ]
  _run_gate --root "$ROOT" --paths "records/failure-modes/ok.md .index" --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  _pad_to "$ROOT/records/failure-modes/big.md" fm.big 32769
  [ "$(wc -c < "$ROOT/records/failure-modes/big.md" | tr -d '[:space:]')" -eq 32769 ]
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "records/failure-modes/big.md .index" --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"BLOCK [size]"* ]]
  [[ "$output" == *"32768"* ]]
  [ "$(_commit_count)" -eq "$before" ]
}

# ---- AC13: required-section flag block path ----
@test "AC13: LINT_SECTIONS_REQUIRED=1 makes a missing section abort with a queue entry" {
  cat > "$ROOT/records/decisions/d.md" <<'EOF'
---
id: dec.d
kind: decision
date: 2026-09-05
keywords: [k]
links: {}
status: active
description: a decision missing its Chosen path section for the flag-block test.
---
# d
## Goal
g
## Outcome
o
EOF
  local before; before=$(_commit_count)
  LINT_SECTIONS_REQUIRED=1 COMMIT_RECORDS_NO_PUSH=1 run bash "$GATE" \
    --root "$ROOT" --paths "records/decisions/d.md .index" --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"BLOCK [sections]"* ]]
  [ "$(_commit_count)" -eq "$before" ]
  grep -q "d.md" "$QUEUE"
}

# ---- AC14: rebuilt index lands in the record's own commit ----
@test "AC14: the single commit contains both the record and the .index" {
  _fm "$ROOT/records/failure-modes/rec.md" fm.rec
  # --paths omits .index deliberately: the gate must add it internally.
  _run_gate --root "$ROOT" --paths "records/failure-modes/rec.md" --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  local stat; stat="$(git -C "$ROOT" show --stat --format='' HEAD)"
  [[ "$stat" == *"records/failure-modes/rec.md"* ]]
  [[ "$stat" == *".index/"* ]]
  # no separate index-only commit, and nothing left unstaged
  [ -z "$(git -C "$ROOT" status --porcelain)" ]
}

# ---- AC15: push conflict -> rebase --abort, clean tree, queue, no force ----
@test "AC15: a push rejected with a non-fast-forwardable rebase aborts cleanly and queues" {
  _remote_fixture "records/failure-modes/contested.md" fm.contested
  _fm "$A/records/failure-modes/contested.md" fm.contested LOCAL
  # push NOT skipped here
  PROCEDURES_STATE_DIR="$FIX/state" run env CODEX_ROOT="$A" bash "$GATE" \
    --root "$A" --paths "records/failure-modes/contested.md .index" --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"BLOCK [push]"* ]]
  [ -z "$(git -C "$A" status --porcelain)" ]              # tree clean
  [ ! -d "$A/.git/rebase-merge" ] && [ ! -d "$A/.git/rebase-apply" ]   # no rebase in progress
  git -C "$A" log -1 --format=%s | grep -q "records("      # local commit retained
  grep -q "check: push" "$QUEUE"                           # queued
}

# ---- AC16: duplicate id created by the merge (whole-root scan) ----
@test "AC16: a staged record colliding with one already on history is blocked" {
  _fm "$ROOT/records/failure-modes/existing.md" fm.dup
  git -C "$ROOT" add -A; git -C "$ROOT" commit -qm existing
  _fm "$ROOT/records/failure-modes/incoming.md" fm.dup   # collides with committed one
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "records/failure-modes/incoming.md .index" \
    --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"duplicate id"* ]]
  [ "$(_commit_count)" -eq "$before" ]
}

# ---- AC17: case-twin paths ----
@test "AC17: two paths differing only by case are blocked" {
  _fm "$ROOT/records/failure-modes/Rec.md" fm.Rec
  git -C "$ROOT" add -A; git -C "$ROOT" commit -qm cased
  _fm "$ROOT/records/failure-modes/rec.md" fm.rec
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "records/failure-modes/rec.md .index" \
    --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"BLOCK [case-twin]"* ]]
  [ "$(_commit_count)" -eq "$before" ]
}

# ---- AC18: a record with no frontmatter block is blocked, not warned ----
@test "AC18: a fence-less record is rejected" {
  printf '# no frontmatter\n\njust text\n' > "$ROOT/records/failure-modes/nofence.md"
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "records/failure-modes/nofence.md .index" \
    --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"BLOCK [fence-block]"* ]]
  [ "$(_commit_count)" -eq "$before" ]
}

# ---- AC19: a non-record path in --paths is rejected before git add ----
@test "AC19: a non-record path in --paths is rejected before git add" {
  _fm "$ROOT/records/failure-modes/rec.md" fm.rec
  printf 'token: xoxb-1-2\n' > "$ROOT/records/failure-modes/notes.txt"
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "records/failure-modes/rec.md records/failure-modes/notes.txt" \
    --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"records/failure-modes/notes.txt"* ]]
  [ "$(_commit_count)" -eq "$before" ]
  [ -z "$(git -C "$ROOT" diff --cached --name-only)" ]     # nothing staged
}

# ---- AC19 compat: legacy .index in --paths still commits and stages the index ----
@test "AC19: legacy --paths with .index still commits and includes .index/ in the commit" {
  _fm "$ROOT/records/failure-modes/rec.md" fm.rec
  _run_gate --root "$ROOT" --paths "records/failure-modes/rec.md .index" --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  local stat; stat="$(git -C "$ROOT" show --stat --format='' HEAD)"
  [[ "$stat" == *"records/failure-modes/rec.md"* ]]
  [[ "$stat" == *".index/"* ]]
}

# ---- AC19: a valid-frontmatter .md outside the record directories is refused ----
@test "AC19: a valid-frontmatter .md outside the record directories is refused and left untouched" {
  _fm "$ROOT/records/failure-modes/rec.md" fm.rec
  mkdir -p "$ROOT/docs"
  _fm "$ROOT/docs/page.md" fm.page
  local before; before=$(_commit_count)
  local page_cs; page_cs="$(shasum < "$ROOT/docs/page.md")"
  _run_gate --root "$ROOT" --paths "records/failure-modes/rec.md docs/page.md" \
    --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"outside the record directories"* ]]
  [[ "$output" == *"docs/page.md"* ]]
  [ "$(_commit_count)" -eq "$before" ]
  [ -z "$(git -C "$ROOT" diff --cached --name-only)" ]
  local page_cs_after; page_cs_after="$(shasum < "$ROOT/docs/page.md")"
  [ "$page_cs_after" = "$page_cs" ]
}

# ---- AC20: metadata cap is a byte budget, not a character count ----
@test "AC20: commit metadata cap is measured in bytes, not characters" {
  _fm "$ROOT/records/failure-modes/rec.md" fm.rec
  # 1500 × the 2-byte UTF-8 char é = 3000 bytes > 2048. Build it from raw bytes
  # (\303\251) so the test does not depend on the runner locale.
  local why; why="$(printf '\303\251%.0s' $(seq 1 1500))"
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "records/failure-modes/rec.md" \
    --what x --why "$why" --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"BLOCK [metadata]"* ]]
  [ "$(_commit_count)" -eq "$before" ]
  # exactly 2048 ASCII bytes is within the cap and commits.
  _fm "$ROOT/records/failure-modes/ok.md" fm.ok
  local pad; pad="$(printf 'x%.0s' $(seq 1 2048))"
  _run_gate --root "$ROOT" --paths "records/failure-modes/ok.md" \
    --what x --why "$pad" --source s --evidence e
  [ "$status" -eq 0 ]
}

# ---- AC21: push retry — rebase imports an upstream DUPLICATE id and is blocked ----
@test "AC21: push retry — rebase imports an upstream duplicate id and is blocked" {
  _remote_fixture "records/failure-modes/remote.md" fm.same
  _fm "$A/records/failure-modes/local.md" fm.same LOCAL
  PROCEDURES_STATE_DIR="$FIX/state" run env CODEX_ROOT="$A" bash "$GATE" \
    --root "$A" --paths "records/failure-modes/local.md" --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"BLOCK [duplicate-id]"* ]]
  grep -q "check: duplicate-id" "$QUEUE"
  [ ! -d "$A/.git/rebase-merge" ] && [ ! -d "$A/.git/rebase-apply" ]   # no rebase in progress
}

# ---- AC22: push retry — rebase imports a distinct upstream record, reindexes, and pushes ----
@test "AC22: push retry — rebase imports a distinct upstream record, reindexes, and pushes" {
  _remote_fixture "records/failure-modes/remote.md" fm.remote
  _fm "$A/records/failure-modes/local.md" fm.local LOCAL
  PROCEDURES_STATE_DIR="$FIX/state" run env CODEX_ROOT="$A" bash "$GATE" \
    --root "$A" --paths "records/failure-modes/local.md" --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  [[ "$output" == *"committed and pushed"* ]]
  [ "$(git -C "$A" rev-parse HEAD)" = "$(git -C "$REMOTE" rev-parse main)" ]   # remote tip == local HEAD
  [ -z "$(git -C "$A" status --porcelain)" ]                                   # tree clean
  grep -q "fm.local" "$A/.index/map.tsv"
  grep -q "fm.remote" "$A/.index/map.tsv"
  git -C "$A" diff --quiet -- .index                                           # committed index == working copy
}

# _clone <name> — a clone of a bare remote of $ROOT (created on first call),
# configured like _init_root. Sets REMOTE; prints nothing.
_clone() {
  REMOTE="$FIX/remote.git"
  [ -d "$REMOTE" ] || git clone -q --bare "$ROOT" "$REMOTE"
  git clone -q "$REMOTE" "$FIX/$1"
  git -C "$FIX/$1" config user.email t@t.com; git -C "$FIX/$1" config user.name t
  git -C "$FIX/$1" config commit.gpgsign false; git -C "$FIX/$1" config core.hooksPath /dev/null
}

@test "AC25: a dirty tracked file outside --paths (mistakes.jsonl) does not block the initial pull" {
  _clone A; A="$FIX/A"
  printf '{"a":1}\n' > "$A/mistakes.jsonl"
  git -C "$A" add mistakes.jsonl; git -C "$A" commit -qm jsonl; git -C "$A" push -q origin main
  printf '{"b":2}\n' >> "$A/mistakes.jsonl"                                  # log-record.sh-style append
  _fm "$A/records/failure-modes/local.md" fm.local LOCAL
  COMMIT_RECORDS_NO_PUSH=1 run env CODEX_ROOT="$A" bash "$GATE" \
    --root "$A" --paths "records/failure-modes/local.md" --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  git -C "$A" log -1 --name-only --format= | grep -q "records/failure-modes/local.md"
  [ "$(git -C "$A" status --porcelain)" = " M mistakes.jsonl" ]               # left dirty, not committed
}

@test "AC27: an autostash that conflicts with upstream aborts, commits nothing, restores the local edit" {
  _clone A; _clone B; A="$FIX/A"; B="$FIX/B"
  _fm "$B/records/failure-modes/anchor.md" fm.anchor REMOTE-EDIT
  git -C "$B" commit -qam remote; git -C "$B" push -q origin main
  _fm "$A/records/failure-modes/anchor.md" fm.anchor LOCAL-EDIT
  pre="$(git -C "$A" rev-parse HEAD)"
  COMMIT_RECORDS_NO_PUSH=1 run env CODEX_ROOT="$A" bash "$GATE" \
    --root "$A" --paths "records/failure-modes/anchor.md" --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"BLOCK [pull]"* ]]
  [ "$(git -C "$A" rev-parse HEAD)" = "$pre" ]                                 # nothing committed
  grep -q LOCAL-EDIT "$A/records/failure-modes/anchor.md"                     # local edit restored
  ! grep -q '<<<<<<<' "$A/records/failure-modes/anchor.md" || false
  [ -z "$(git -C "$A" ls-files -u)" ]
  [ -z "$(git -C "$A" stash list)" ]                                          # stash not left behind
}

# mistakes.jsonl is append-only on every machine, so the gate sets merge=union
# for it: two machines' appends merge instead of wedging the store forever.
@test "AC28: mistakes.jsonl appended both locally and upstream merges by union, never commits markers" {
  _clone A; _clone B; A="$FIX/A"; B="$FIX/B"
  printf '{"a":1}\n' > "$A/mistakes.jsonl"
  git -C "$A" add mistakes.jsonl; git -C "$A" commit -qm jsonl; git -C "$A" push -q origin main
  git -C "$B" pull -q
  printf '{"remote":1}\n' >> "$B/mistakes.jsonl"; git -C "$B" commit -qam remote; git -C "$B" push -q origin main
  printf '{"local":1}\n' >> "$A/mistakes.jsonl"
  _fm "$A/records/failure-modes/local.md" fm.local LOCAL
  COMMIT_RECORDS_NO_PUSH=1 run env CODEX_ROOT="$A" bash "$GATE" \
    --root "$A" --paths "records/failure-modes/local.md" --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  git -C "$A" log -1 --name-only --format= | grep -q "records/failure-modes/local.md"
  grep -q '"local"' "$A/mistakes.jsonl"
  grep -q '"remote"' "$A/mistakes.jsonl"
  run grep -q '<<<<<<<' "$A/mistakes.jsonl"
  [ "$status" -ne 0 ]
  [ -z "$(git -C "$A" ls-files -u)" ]
  [ -z "$(git -C "$A" stash list)" ]
  [ "$(git -C "$A" status --porcelain)" = " M mistakes.jsonl" ]               # not in --paths: left dirty
}

@test "AC31: two clones append to mistakes.jsonl; B pushes first; A's gate commits and pushes both rows" {
  _clone A; _clone B; A="$FIX/A"; B="$FIX/B"
  printf '{"a":1}\n' > "$A/mistakes.jsonl"
  git -C "$A" add mistakes.jsonl; git -C "$A" commit -qm jsonl; git -C "$A" push -q origin main
  git -C "$B" pull -q
  printf '{"fromB":1}\n' >> "$B/mistakes.jsonl"; git -C "$B" commit -qam b; git -C "$B" push -q origin main
  printf '{"fromA":1}\n' >> "$A/mistakes.jsonl"
  run env CODEX_ROOT="$A" bash "$GATE" --root "$A" --paths "mistakes.jsonl" --what "1 mistake" --why w --source s --evidence e
  [ "$status" -eq 0 ]
  [[ "$output" == *"committed and pushed"* ]]
  local remote_rows; remote_rows="$(git -C "$REMOTE" show main:mistakes.jsonl)"
  [[ "$remote_rows" == *'"fromA"'* ]]
  [[ "$remote_rows" == *'"fromB"'* ]]
  [ -z "$(git -C "$A" status --porcelain)" ]
}

@test "AC26: a store that gitignores .index/ still commits the record (index left local)" {
  printf '.index/\n' > "$ROOT/.gitignore"
  git -C "$ROOT" add .gitignore; git -C "$ROOT" commit -qm ignore-index
  _fm "$ROOT/records/failure-modes/local.md" fm.local LOCAL
  _run_gate --root "$ROOT" --paths "records/failure-modes/local.md" --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  git -C "$ROOT" log -1 --name-only --format= | grep -q "records/failure-modes/local.md"
  ! git -C "$ROOT" log -1 --name-only --format= | grep -q "^.index/" || false
  [ -f "$ROOT/.index/map.tsv" ]                                                # still built locally
}

@test "AC26: an ignored .index with nothing tracked never reaches git add -u (newer git exits 128 on it)" {
  # git 2.55 exits 128 on `git add -u -- .index` when nothing under .index is
  # tracked; 2.39 exits 0, so the real git cannot pin the guard on every box.
  # A shim first on PATH reproduces the newer behaviour on any git version. It
  # marks any `git add` naming .index, not one exact spelling, so a respelled
  # call (--update, -A) cannot slip past it.
  git_shim "$(cat <<'SNIP'
if [ "${args[0]:-}" = "add" ]; then
  for a in "${args[@]:1}"; do
    case "$a" in
      .index|.index/|.index/*)
        if [ -z "$("$real" -C "$dir" ls-files -- .index)" ]; then
          : > "$shim_dir/add-index"
          echo "error: pathspec '.index' did not match any file(s) known to git" >&2
          exit 128
        fi ;;
    esac
  done
fi
SNIP
)"
  printf '.index/\n' > "$ROOT/.gitignore"
  git -C "$ROOT" add .gitignore; git -C "$ROOT" commit -qm ignore-index
  _fm "$ROOT/records/failure-modes/local.md" fm.local LOCAL
  PATH="$GIT_SHIM_DIR:$PATH" _run_gate --root "$ROOT" --paths "records/failure-modes/local.md" --what x --why w --source s --evidence e
  [ -f "$GIT_SHIM_DIR/invoked" ]       # the shim was on PATH, so the next line cannot pass vacuously
  [ ! -f "$GIT_SHIM_DIR/add-index" ]   # the guard kept git add away from the untracked .index
  [ "$status" -eq 0 ]
}

@test "AC26: a failing git ls-files on an ignored .index aborts the commit instead of skipping the restage" {
  # A failed ls-files must not read as "nothing tracked": a tracked index would go unstaged.
  git_shim "$(cat <<'SNIP'
if [ "${args[*]:-}" = "ls-files -- .index" ]; then
  echo "fatal: ls-files broke" >&2
  exit 128
fi
SNIP
)"
  printf '.index/\n' > "$ROOT/.gitignore"
  git -C "$ROOT" add .gitignore; git -C "$ROOT" commit -qm ignore-index
  local before; before="$(git -C "$ROOT" rev-parse HEAD)"
  _fm "$ROOT/records/failure-modes/local.md" fm.local LOCAL
  PATH="$GIT_SHIM_DIR:$PATH" _run_gate --root "$ROOT" --paths "records/failure-modes/local.md" --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"git ls-files failed for: .index"* ]]
  [ "$(git -C "$ROOT" rev-parse HEAD)" = "$before" ]                           # nothing committed
}

@test "fixtures ignore the system gitconfig (GIT_CONFIG_NOSYSTEM)" {
  # A poisoned system config is the only way to see the isolation; /etc/gitconfig is not writable in a test.
  # Kept in each git-fixture suite on purpose: it pins that suite's own setup() call to the fixture helper.
  printf '[push]\n\tdefault = nothing\n' > "$FIX/system.gitconfig"
  GIT_CONFIG_SYSTEM="$FIX/system.gitconfig" run git -C "$ROOT" config --get push.default
  [ "$status" -eq 1 ]   # 1 = key not set; any other code means git itself failed
  [ -z "$output" ]
}

@test "AC29: index files tracked before .index/ was gitignored still get the rebuilt index staged" {
  _fm "$ROOT/records/failure-modes/first.md" fm.first FIRST
  _run_gate --root "$ROOT" --paths "records/failure-modes/first.md" --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  git -C "$ROOT" ls-files -- .index | grep -q .                               # index tracked
  printf '.index/\n' > "$ROOT/.gitignore"
  git -C "$ROOT" add .gitignore; git -C "$ROOT" commit -qm ignore-index        # rule added afterwards
  _fm "$ROOT/records/failure-modes/second.md" fm.second SECOND
  _run_gate --root "$ROOT" --paths "records/failure-modes/second.md" --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  git -C "$ROOT" log -1 --name-only --format= | grep -q "records/failure-modes/second.md"
  git -C "$ROOT" log -1 --name-only --format= | grep -q "^.index/"           # rebuilt tracked index staged
  [ -z "$(git -C "$ROOT" status --porcelain -- .index)" ]
}

# ---- AC23: -file metadata forms carry file content verbatim, no shell eval ----
@test "AC23: --why-file/--source-file/--evidence-file pass file content verbatim into the commit body" {
  _fm "$ROOT/records/failure-modes/rec.md" fm.rec
  local d="$PROCEDURES_STATE_DIR/tmp/commit-x"; mkdir -p "$d"
  # First line is a shell-injection payload; second line is a heredoc-terminator
  # lookalike. Neither must be interpreted — the value never reaches the shell.
  local inj="x'; echo INJECTED; \$(touch \"$FIX/pwned\") \`id\`"
  printf '%s\n__CR__\n' "$inj" > "$d/why.txt"
  printf 's\n' > "$d/source.txt"
  printf 'e\n' > "$d/evidence.txt"
  _run_gate --root "$ROOT" --paths "records/failure-modes/rec.md" \
    --what x --why-file "$d/why.txt" --source-file "$d/source.txt" --evidence-file "$d/evidence.txt"
  [ "$status" -eq 0 ]
  git -C "$ROOT" log -1 --format=%B | grep -qF "$inj"   # verbatim in the body
  [ ! -e "$FIX/pwned" ]                                 # payload never executed
}

# ---- AC23: a missing --why-file is a usage error and commits nothing ----
@test "AC23: a missing --why-file is a usage error and nothing is committed" {
  _fm "$ROOT/records/failure-modes/rec.md" fm.rec
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "records/failure-modes/rec.md" \
    --what x --why-file "$FIX/nope.txt" --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"--why-file"* ]]
  [ "$(_commit_count)" -eq "$before" ]
}

# ---- AC23: inline and -file forms of one field are mutually exclusive ----
@test "AC23: --why and --why-file together are rejected" {
  _fm "$ROOT/records/failure-modes/rec.md" fm.rec
  local d="$PROCEDURES_STATE_DIR/tmp/commit-x"; mkdir -p "$d"; printf 'w\n' > "$d/why.txt"
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "records/failure-modes/rec.md" \
    --what x --why w --why-file "$d/why.txt" --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"exclusive"* ]]
  [ "$(_commit_count)" -eq "$before" ]
}

# ---- AC23: a directory passed to --why-file is a usage error ----
@test "AC23: a directory passed to --why-file is a usage error and nothing is committed" {
  _fm "$ROOT/records/failure-modes/rec.md" fm.rec
  local d="$PROCEDURES_STATE_DIR/whydir"; mkdir -p "$d"
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "records/failure-modes/rec.md" \
    --what x --why-file "$d" --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"--why-file"* ]]
  [[ "$output" == *"regular file"* ]]
  [ "$(_commit_count)" -eq "$before" ]
}

# ---- AC23: a --why-file outside the procedures state dir is refused ----
@test "AC23: a --why-file outside the procedures state dir is refused and nothing is committed" {
  _fm "$ROOT/records/failure-modes/rec.md" fm.rec
  # State dir exists, so it is containment — not existence — that refuses.
  mkdir -p "$PROCEDURES_STATE_DIR/tmp/commit-x"
  printf 'w\n' > "$FIX/outside-why.txt"
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "records/failure-modes/rec.md" \
    --what x --why-file "$FIX/outside-why.txt" --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"state dir"* ]]
  [ "$(_commit_count)" -eq "$before" ]
}

# ---- AC23: a symlinked --why-file is refused ----
@test "AC23: a symlinked --why-file is refused" {
  _fm "$ROOT/records/failure-modes/rec.md" fm.rec
  # A link that lives INSIDE the state dir but points OUTSIDE it must be refused
  # for being a symlink — the containment case cannot vouch for the target.
  mkdir -p "$PROCEDURES_STATE_DIR/tmp/commit-x"
  printf 's3cr3t\n' > "$FIX/secret.txt"
  ln -s "$FIX/secret.txt" "$PROCEDURES_STATE_DIR/tmp/commit-x/why.txt"
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "records/failure-modes/rec.md" \
    --what x --why-file "$PROCEDURES_STATE_DIR/tmp/commit-x/why.txt" --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"symlink"* ]]
  [ "$(_commit_count)" -eq "$before" ]
}

# ---- AC23: -file value is not trimmed through command substitution ----
@test "AC23: --why-file does not trim the value through command substitution" {
  _fm "$ROOT/records/failure-modes/rec.md" fm.rec
  local d="$PROCEDURES_STATE_DIR/tmp/commit-x"; mkdir -p "$d"
  # Write a why file with exactly three trailing newlines
  printf 'first line\n\n\n' > "$d/why.txt"
  _run_gate --root "$ROOT" --paths "records/failure-modes/rec.md" \
    --what x --why-file "$d/why.txt" --source s --evidence e
  [ "$status" -eq 0 ]
  # First prove the value landed at all (so the newline check below cannot pass
  # vacuously — e.g. if "why:" carried no value the grep -A1 would match nothing
  # and sed would yield empty, faking a pass).
  git -C "$ROOT" log -1 --format=%B | grep -qF 'why: first line'
  # Then verify trailing newlines survived. Git normalizes trailing blank lines
  # in commit messages, so we cannot rely on log -1 --format=%B to see them all;
  # instead, the line immediately after "why: first line" being empty proves at
  # least one newline made it through (command-substitution trimming would have
  # removed all of them).
  local line_after_why
  line_after_why="$(git -C "$ROOT" log -1 --format=%B | grep -A1 '^why: first line$' | sed -n 2p)"
  [ -z "$line_after_why" ]
}

# ---- AC24: a symlinked record path is refused before git add ----
@test "AC24: a symlinked .md under --root is rejected before git add" {
  _fm "$FIX/outside.md" fm.outside
  ln -s "$FIX/outside.md" "$ROOT/records/failure-modes/link.md"
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "records/failure-modes/link.md" \
    --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"symlink"* ]]
  [ "$(_commit_count)" -eq "$before" ]
  [ -z "$(git -C "$ROOT" diff --cached --name-only)" ]   # nothing staged
}

# ---- AC30: root-relative mistakes.jsonl rides in --paths (issue #25) ----
# log-record.sh appends mistakes to <root>/mistakes.jsonl; the librarian must be
# able to commit those appends in the same wake. Only ADDED rows are scanned, so
# an old row already in history never blocks a new append.

# _committed_jsonl <rows…> — commit mistakes.jsonl at the root with these rows.
_committed_jsonl() {
  printf '%s\n' "$@" > "$ROOT/mistakes.jsonl"
  git -C "$ROOT" add mistakes.jsonl; git -C "$ROOT" commit -qm jsonl
}

@test "AC30: --paths mistakes.jsonl alone commits the appended rows" {
  _committed_jsonl '{"old":"/Users/alice/x"}'      # historic leak: not an added line
  printf '{"new":1}\n' >> "$ROOT/mistakes.jsonl"
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "mistakes.jsonl" --what "1 mistake" --why w --source s --evidence e
  [ "$status" -eq 0 ]
  [ "$(_commit_count)" -eq "$((before + 1))" ]
  git -C "$ROOT" log -1 --name-only --format= | grep -qx "mistakes.jsonl"
  [ -z "$(git -C "$ROOT" status --porcelain -- mistakes.jsonl)" ]
}

@test "AC30: mistakes.jsonl (untracked) and a record .md land in one commit" {
  printf '{"new":1}\n' > "$ROOT/mistakes.jsonl"
  _fm "$ROOT/records/failure-modes/rec.md" fm.rec
  _run_gate --root "$ROOT" --paths "records/failure-modes/rec.md mistakes.jsonl" \
    --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  local files; files="$(git -C "$ROOT" log -1 --name-only --format=)"
  [[ "$files" == *"mistakes.jsonl"* ]]
  [[ "$files" == *"records/failure-modes/rec.md"* ]]
}

@test "AC30: only the root-relative mistakes.jsonl is accepted; other non-.md paths are still refused" {
  mkdir -p "$ROOT/sub"; printf '{}\n' > "$ROOT/sub/mistakes.jsonl"; printf '{}\n' > "$ROOT/other.jsonl"
  local before; before=$(_commit_count)
  for p in sub/mistakes.jsonl other.jsonl; do
    _run_gate --root "$ROOT" --paths "$p" --what x --why w --source s --evidence e
    [ "$status" -ne 0 ]
    [[ "$output" == *"not a record .md file: $p"* ]]
  done
  [ "$(_commit_count)" -eq "$before" ]
}

@test "AC30: a leaky added row is quarantined; the clean rows still commit" {
  _committed_jsonl '{"old":1}'
  printf '{"leak":"ghp_abcdefghijklmnopqrstuvwxyz0123456789"}\n{"clean":1}\n' >> "$ROOT/mistakes.jsonl"
  _fm "$ROOT/records/failure-modes/rec.md" fm.rec
  _run_gate --root "$ROOT" --paths "records/failure-modes/rec.md mistakes.jsonl" \
    --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  local committed; committed="$(git -C "$ROOT" show HEAD:mistakes.jsonl)"
  [[ "$committed" == *'"clean"'* ]]
  [[ "$committed" != *ghp_* ]]
  git -C "$ROOT" log -1 --name-only --format= | grep -q "records/failure-modes/rec.md"
  grep -q 'ghp_abcdefghij' "$PROCEDURES_STATE_DIR/mistakes.quarantine.jsonl"
  grep -q 'mistakes.jsonl line 2.*GitHub token' "$QUEUE"
  run grep -q 'ghp_' "$QUEUE"
  [ "$status" -ne 0 ]                                                         # queue never holds the secret
  [ -z "$(git -C "$ROOT" status --porcelain)" ]
}

@test "AC30: mistakes.jsonl is append-only — a removed row aborts" {
  _committed_jsonl '{"one":1}' '{"two":2}'
  printf '{"one":1}\n{"three":3}\n' > "$ROOT/mistakes.jsonl"
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "mistakes.jsonl" --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"append-only"* ]]
  [ "$(_commit_count)" -eq "$before" ]
}

@test "AC30: a NUL byte in mistakes.jsonl aborts instead of scanning nothing" {
  _committed_jsonl '{"one":1}'
  printf '{"two":"/Users/alice/x"}\0\n' >> "$ROOT/mistakes.jsonl"
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "mistakes.jsonl" --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"NUL"* ]]
  [ "$(_commit_count)" -eq "$before" ]
}

# ---- round 2: glued rows, quarantine mode/lock/release, honest subject ----
LOG_RECORD_SH="$BATS_TEST_DIRNAME/../../scripts/log-record.sh"

# _log_mistake — append one row to $ROOT/mistakes.jsonl through log-record.sh.
_log_mistake() {
  CODEX_ROOT="$ROOT" MISTAKES_JSONL="$ROOT/mistakes.jsonl" bash "$LOG_RECORD_SH" mistake \
    --category c --trigger t --description "${1:-d}" --correction x --severity low
}

@test "AC32: log-record terminates a newline-less last row before appending" {
  printf '{"a":1}' > "$ROOT/mistakes.jsonl"
  run _log_mistake
  [ "$status" -eq 0 ]
  [ "$(wc -l < "$ROOT/mistakes.jsonl")" -eq 2 ]
  [ "$(head -1 "$ROOT/mistakes.jsonl")" = '{"a":1}' ]
}

@test "AC32: a committed row with no trailing newline does not wedge the next append" {
  printf '{"a":1}' > "$ROOT/mistakes.jsonl"
  git -C "$ROOT" add mistakes.jsonl; git -C "$ROOT" commit -qm jsonl
  _log_mistake new-row
  _run_gate --root "$ROOT" --paths "mistakes.jsonl" --what "1 mistake" --why w --source s --evidence e
  [ "$status" -eq 0 ]
  [ "$(git -C "$ROOT" show HEAD:mistakes.jsonl | wc -l)" -eq 2 ]
  git -C "$ROOT" show HEAD:mistakes.jsonl | grep -q new-row
  [ -z "$(git -C "$ROOT" status --porcelain)" ]
}

@test "AC32: a row glued onto a newline-less last row commits; its new text is scanned" {
  printf '{"a":1}' > "$ROOT/mistakes.jsonl"
  git -C "$ROOT" add mistakes.jsonl; git -C "$ROOT" commit -qm jsonl
  printf '{"b":2}\n' >> "$ROOT/mistakes.jsonl"              # an old writer glued it on
  _run_gate --root "$ROOT" --paths "mistakes.jsonl" --what "1 mistake" --why w --source s --evidence e
  [ "$status" -eq 0 ]
  git -C "$ROOT" show HEAD:mistakes.jsonl | grep -q '"b":2'
}

@test "AC32: a removed row elsewhere still aborts even when a row is appended" {
  _committed_jsonl '{"one":1}' '{"two":2}'
  printf '{"two":2}\n{"three":3}\n' > "$ROOT/mistakes.jsonl"
  _run_gate --root "$ROOT" --paths "mistakes.jsonl" --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"append-only"* ]]
}

# _leak_row — a row --strict quarantines.
_leak_row() { printf '{"leak":"ghp_abcdefghijklmnopqrstuvwxyz0123456789"}\n' >> "$ROOT/mistakes.jsonl"; }

@test "AC33: the quarantine file is private (mode 600) and the subject counts what was quarantined" {
  _committed_jsonl '{"old":1}'
  _leak_row; printf '{"clean":1}\n' >> "$ROOT/mistakes.jsonl"
  _run_gate --root "$ROOT" --paths "mistakes.jsonl" --what "2 mistakes" --why w --source s --evidence e
  [ "$status" -eq 0 ]
  [ "$(_mode "$PROCEDURES_STATE_DIR/mistakes.quarantine.jsonl")" = "600" ]
  [[ "$(git -C "$ROOT" log -1 --format=%s)" == *": 1 mistake (1 quarantined)" ]]
  grep -q -- '--release-quarantine' "$QUEUE"
}

@test "AC33: --release-quarantine puts this root's quarantined rows back for a re-run" {
  _committed_jsonl '{"old":1}'
  _leak_row
  _run_gate --root "$ROOT" --paths "mistakes.jsonl" --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  run grep -q ghp_ "$ROOT/mistakes.jsonl"; [ "$status" -ne 0 ]
  run bash "$GATE" --release-quarantine "$ROOT"
  [ "$status" -eq 0 ]
  grep -q 'ghp_abcdefghij' "$ROOT/mistakes.jsonl"
  run grep -q ghp_ "$PROCEDURES_STATE_DIR/mistakes.quarantine.jsonl"; [ "$status" -ne 0 ]
}

@test "AC33: the quarantine rewrite waits on the mistakes lock and aborts when it stays held" {
  _committed_jsonl '{"old":1}'
  _leak_row
  mkdir "$ROOT/.git/mistakes.lock.d"
  local before; before="$(cat "$ROOT/mistakes.jsonl")"
  MISTAKES_NO_FLOCK=1 MISTAKES_LOCK_WAIT_SECS=0 \
    _run_gate --root "$ROOT" --paths "mistakes.jsonl" --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"lock"* ]]
  [ "$(cat "$ROOT/mistakes.jsonl")" = "$before" ]
}

@test "AC33: log-record's append takes the same mistakes lock" {
  mkdir "$ROOT/.git/mistakes.lock.d"
  MISTAKES_NO_FLOCK=1 MISTAKES_LOCK_WAIT_SECS=0 run _log_mistake
  [ "$status" -ne 0 ]
  [ ! -s "$ROOT/mistakes.jsonl" ]
}

@test "AC33: a scanner failure aborts instead of quarantining" {
  local bin="$FIX/plugin/scripts"                          # a plugin copy whose strict scan breaks
  mkdir -p "$FIX/plugin"
  cp -R "$BATS_TEST_DIRNAME/../../scripts" "$bin"
  ln -s "$(cd "$BATS_TEST_DIRNAME/../../skills" && pwd)" "$FIX/plugin/skills"
  mv "$bin/check-sanitization.sh" "$bin/real-check-sanitization.sh"
  cat > "$bin/check-sanitization.sh" <<'EOF'
#!/usr/bin/env bash
[ "$1" = "--strict" ] && { echo "check-sanitization: FAIL: - — could not scan (grep exit 2); failing closed"; exit 1; }
exec bash "$(dirname "$0")/real-check-sanitization.sh" "$@"
EOF
  _committed_jsonl '{"old":1}'
  printf '{"new":1}\n' >> "$ROOT/mistakes.jsonl"
  COMMIT_RECORDS_NO_PUSH=1 run bash "$bin/commit-records.sh" \
    --root "$ROOT" --paths "mistakes.jsonl" --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"BLOCK [jsonl]"* ]]
  [ ! -e "$PROCEDURES_STATE_DIR/mistakes.quarantine.jsonl" ]
}

@test "AC34: a gate call with nothing to stage exits 0 and queues nothing" {
  _fm "$ROOT/records/failure-modes/rec.md" fm.rec
  _run_gate --root "$ROOT" --paths "records/failure-modes/rec.md" --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "records/failure-modes/rec.md" --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  [[ "$output" == *"nothing to commit"* ]]
  [ "$(_commit_count)" -eq "$before" ]
  [ ! -e "$QUEUE" ]
}

@test "AC32: a leaky row glued onto the last row is quarantined; the old row stays" {
  printf '{"a":1}' > "$ROOT/mistakes.jsonl"
  git -C "$ROOT" add mistakes.jsonl; git -C "$ROOT" commit -qm jsonl
  printf '{"leak":"ghp_abcdefghijklmnopqrstuvwxyz0123456789"}\n{"b":2}\n' >> "$ROOT/mistakes.jsonl"
  _run_gate --root "$ROOT" --paths "mistakes.jsonl" --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  [ "$(git -C "$ROOT" show HEAD:mistakes.jsonl)" = "$(printf '{"a":1}\n{"b":2}')" ]
  grep -q 'ghp_abcdefghij' "$PROCEDURES_STATE_DIR/mistakes.quarantine.jsonl"
  [ -z "$(git -C "$ROOT" status --porcelain)" ]
}

# ---- round 3: split tokens, quarantine lock + atomic rewrite, safe release ----

# _glued_head <text> — commit mistakes.jsonl holding <text> with no newline.
_glued_head() {
  printf '%s' "$1" > "$ROOT/mistakes.jsonl"
  git -C "$ROOT" add mistakes.jsonl; git -C "$ROOT" commit -qm jsonl
}

@test "AC35: a token split across a glued row is quarantined; HEAD never holds it whole" {
  _glued_head '{"n":"ghp_AbCdEfGhIj'
  printf 'KlMnOpQrStUvWxYz0123456789"}\n' >> "$ROOT/mistakes.jsonl"
  _run_gate --root "$ROOT" --paths "mistakes.jsonl" --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  git -C "$ROOT" show HEAD:mistakes.jsonl > "$FIX/head"
  run grep -q KlMnOp "$FIX/head"; [ "$status" -ne 0 ]
  grep -q KlMnOp "$PROCEDURES_STATE_DIR/mistakes.quarantine.jsonl"
  [ -z "$(git -C "$ROOT" status --porcelain -- mistakes.jsonl)" ]
}

@test "AC35: a glued prefix that already leaks in history does not wedge a clean suffix" {
  _glued_head '{"n":"ghp_abcdefghijklmnopqrstuvwxyz0123'
  printf '","ok":1}\n{"b":2}\n' >> "$ROOT/mistakes.jsonl"
  _run_gate --root "$ROOT" --paths "mistakes.jsonl" --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  git -C "$ROOT" show HEAD:mistakes.jsonl | grep -q '"ok":1'
  [ ! -e "$PROCEDURES_STATE_DIR/mistakes.quarantine.jsonl" ]
}

@test "AC36: the quarantine waits on its own lock under the state dir" {
  _committed_jsonl '{"old":1}'
  _leak_row
  mkdir -p "$PROCEDURES_STATE_DIR/mistakes.quarantine.lock.d"
  local before; before="$(cat "$ROOT/mistakes.jsonl")"
  MISTAKES_NO_FLOCK=1 MISTAKES_LOCK_WAIT_SECS=0 \
    _run_gate --root "$ROOT" --paths "mistakes.jsonl" --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"lock"* ]]
  [ "$(cat "$ROOT/mistakes.jsonl")" = "$before" ]
}

@test "AC36: the quarantine replaces mistakes.jsonl via a temp file, keeping its mode" {
  _committed_jsonl '{"old":1}'
  _leak_row
  chmod 640 "$ROOT/mistakes.jsonl"
  local ino; ino="$(_inode "$ROOT/mistakes.jsonl")"
  _run_gate --root "$ROOT" --paths "mistakes.jsonl" --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  [ "$(_inode "$ROOT/mistakes.jsonl")" != "$ino" ]
  [ "$(_mode "$ROOT/mistakes.jsonl")" = "640" ]
}

@test "AC37: --release-quarantine refuses while mistakes.jsonl has uncommitted changes" {
  _committed_jsonl '{"old":1}'
  _leak_row
  _run_gate --root "$ROOT" --paths "mistakes.jsonl" --what x --why w --source s --evidence e
  printf '{"pending":1}\n' >> "$ROOT/mistakes.jsonl"
  run bash "$GATE" --release-quarantine "$ROOT"
  [ "$status" -ne 0 ]
  [[ "$output" == *"uncommitted"* ]]
  run grep -q ghp_ "$ROOT/mistakes.jsonl"; [ "$status" -ne 0 ]
  grep -q ghp_ "$PROCEDURES_STATE_DIR/mistakes.quarantine.jsonl"
}

@test "AC37: --release-quarantine warns that rows are re-scanned and tails may not be JSON" {
  _glued_head '{"n":"ghp_AbCdEfGhIj'
  printf 'KlMnOpQrStUvWxYz0123456789"}\n' >> "$ROOT/mistakes.jsonl"
  _run_gate --root "$ROOT" --paths "mistakes.jsonl" --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  run bash "$GATE" --release-quarantine "$ROOT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"re-scanned by the gate"* ]]
  [[ "$output" == *"may not be valid JSON"* ]]
}

@test "AC38: quarantine of every mistake row recounts the subject; records still commit" {
  _committed_jsonl '{"old":1}'
  _leak_row
  _fm "$ROOT/records/failure-modes/rec.md" fm.rec
  _run_gate --root "$ROOT" --paths "records/failure-modes/rec.md mistakes.jsonl" \
    --what "1 failure-mode, 1 mistake" --why w --source s --evidence e
  [ "$status" -eq 0 ]
  [[ "$(git -C "$ROOT" log -1 --format=%s)" == *": 1 failure-mode, 0 mistakes (1 quarantined)" ]]
}

@test "AC38: quarantine with HEAD's .index current commits nothing and leaves the tree clean" {
  _committed_jsonl '{"old":1}'
  printf '{"ok":1}\n' >> "$ROOT/mistakes.jsonl"
  _run_gate --root "$ROOT" --paths "mistakes.jsonl" --what "1 mistake" --why w --source s --evidence e
  [ "$status" -eq 0 ]
  _leak_row
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "mistakes.jsonl" --what "1 mistake" --why w --source s --evidence e
  [ "$status" -eq 0 ]
  [[ "$output" == *"nothing to commit"* ]]
  [ "$(_commit_count)" -eq "$before" ]
  [ -z "$(git -C "$ROOT" status --porcelain)" ]
}

@test "AC38: quarantine on a store whose .index is missing from HEAD commits a refresh index" {
  _committed_jsonl '{"old":1}'
  run git -C "$ROOT" cat-file -e HEAD:.index; [ "$status" -ne 0 ]
  _leak_row
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "mistakes.jsonl" --what "1 mistake" --why w --source s --evidence e
  [ "$status" -eq 0 ]
  [ "$(_commit_count)" -eq $((before + 1)) ]
  [ "$(git -C "$ROOT" log -1 --format=%s)" = "records($(basename "$ROOT")): refresh index" ]
  [ -z "$(git -C "$ROOT" status --porcelain)" ]
  run grep -q ghp_ <(git -C "$ROOT" show HEAD:mistakes.jsonl); [ "$status" -ne 0 ]
}

# ---- claude#41 AC11: rows may carry a `source` key; rollback keeps appending ----

@test "AC11: a commit that adds a mistake row with a source key is accepted" {
  _committed_jsonl '{"old":1}'
  printf '{"session":"s1","source":"s1:653-670","category":"c"}\n' >> "$ROOT/mistakes.jsonl"
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "mistakes.jsonl" --what "1 mistake" --why w --source s --evidence e
  [ "$status" -eq 0 ]
  [ "$(_commit_count)" -eq "$((before + 1))" ]
}

# ---- --root pinned to CODEX_ROOT (headless allowlist leaves later args open) ----

# _other_repo — a second git root whose scripts/validate.sh drops a marker if run.
_other_repo() {
  OTHER="$FIX/other"
  _init_root "$OTHER"
  mkdir -p "$OTHER/scripts"
  printf '#!/usr/bin/env bash\ntouch "%s/validate-ran"\n' "$FIX" > "$OTHER/scripts/validate.sh"
  chmod +x "$OTHER/scripts/validate.sh"
  _fm "$OTHER/records/failure-modes/rec.md" fm.rec
}

@test "root pin: a --root that is not CODEX_ROOT is refused before any check runs" {
  _other_repo
  local before; before="$(git -C "$OTHER" rev-list --count HEAD)"
  CODEX_ROOT="$ROOT" COMMIT_RECORDS_NO_PUSH=1 run bash "$GATE" \
    --root "$OTHER" --paths "records/failure-modes/rec.md" --what x --why w --source s --evidence e
  [ "$status" -eq 2 ]
  [[ "$output" == *"is not CODEX_ROOT"* ]]
  [ ! -e "$FIX/validate-ran" ]
  [ "$(git -C "$OTHER" rev-list --count HEAD)" -eq "$before" ]
}

@test "root pin: an unset CODEX_ROOT is refused" {
  _fm "$ROOT/records/failure-modes/rec.md" fm.rec
  run env -u CODEX_ROOT COMMIT_RECORDS_NO_PUSH=1 bash "$GATE" \
    --root "$ROOT" --paths "records/failure-modes/rec.md" --what x --why w --source s --evidence e
  [ "$status" -eq 2 ]
  [[ "$output" == *"CODEX_ROOT must be set"* ]]
}

@test "root pin: a second --root after the pinned one is refused" {
  _other_repo
  CODEX_ROOT="$ROOT" COMMIT_RECORDS_NO_PUSH=1 run bash "$GATE" --root "$ROOT" \
    --paths "records/failure-modes/rec.md" --root "$OTHER" --what x --why w --source s --evidence e
  [ "$status" -eq 2 ]
  [[ "$output" == *"--root given more than once"* ]]
  [ ! -e "$FIX/validate-ran" ]
}

@test "root pin: a CODEX_ROOT symlink to the same dir as --root is accepted" {
  ln -s "$ROOT" "$FIX/root-link"
  _fm "$ROOT/records/failure-modes/rec.md" fm.rec
  CODEX_ROOT="$FIX/root-link" COMMIT_RECORDS_NO_PUSH=1 run bash "$GATE" \
    --root "$ROOT" --paths "records/failure-modes/rec.md" --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
}

# ---- id slug: normalize's rename never leaves the record's directory ----
# _evil_fm <path> <id> — a valid record whose id would rename it elsewhere.
_evil_fm() { _fm "$1" fm.placeholder; sed -i.bak "s|^id: .*|id: $2|" "$1"; rm -f "$1.bak"; }

@test "id slug: a traversal id BLOCKS before any move; the file stays put, nothing lands outside" {
  _evil_fm "$ROOT/records/failure-modes/evil.md" 'fm./../../../pwn2'
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "records/failure-modes/evil.md" \
    --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"BLOCK [id-slug]"* ]]
  [ -f "$ROOT/records/failure-modes/evil.md" ]
  [ ! -e "$FIX/pwn2.md" ] && [ ! -e "$ROOT/pwn2.md" ] && [ ! -e "$ROOT/records/pwn2.md" ]
  [ -z "$(find "$FIX" -name 'pwn2*' -print)" ]
  [ "$(_commit_count)" -eq "$before" ]
  grep -q "check: id-slug" "$QUEUE"
}

@test "id slug: --normalize alone also refuses a traversal id and moves nothing" {
  _evil_fm "$ROOT/records/failure-modes/evil.md" 'fm.x/../../escaped'
  run bash "$GATE" --normalize --root "$ROOT" --paths "records/failure-modes/evil.md"
  [ "$status" -ne 0 ]
  [ -f "$ROOT/records/failure-modes/evil.md" ]
  [ -z "$(find "$FIX" -name 'escaped*' -print)" ]
}

@test "id slug: a character outside [A-Za-z0-9._-] BLOCKS and the file stays put" {
  _evil_fm "$ROOT/records/failure-modes/odd.md" 'fm.a;b$c'
  _run_gate --root "$ROOT" --paths "records/failure-modes/odd.md" \
    --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"BLOCK [id-slug]"* ]]
  [ -f "$ROOT/records/failure-modes/odd.md" ]
  [ "$(find "$ROOT/records/failure-modes" -name '*.md' | wc -l | tr -d ' ')" -eq 2 ]
}

# ---- memory-file names: never a rename target, a --paths entry, or staged ----
@test "id slug: id dec.CLAUDE (any case) BLOCKS the rename to CLAUDE.md; the file stays put" {
  local id
  for id in dec.CLAUDE dec.claude dec.Agents dec.CLAUDE.local; do
    rm -f "$QUEUE"
    _evil_fm "$ROOT/records/decisions/mem.md" "$id"
    local before; before=$(_commit_count)
    _run_gate --root "$ROOT" --paths "records/decisions/mem.md" \
      --what x --why w --source s --evidence e
    [ "$status" -ne 0 ]
    [[ "$output" == *"BLOCK [id-slug]"* ]]
    [[ "$output" == *"auto-loads as instructions"* ]]
    [ -f "$ROOT/records/decisions/mem.md" ]
    [ "$(find "$ROOT/records/decisions" -type f | wc -l | tr -d ' ')" -eq 1 ]
    [ "$(_commit_count)" -eq "$before" ]
    grep -q "check: id-slug" "$QUEUE"
    rm -f "$ROOT/records/decisions/mem.md"
  done
}

@test "id slug: ids with a non-ASCII or dot/dash-edged slug BLOCK and the file stays put" {
  local id
  for id in 'fm.é' 'fm.ｆｕｌｌ' 'fm..' 'fm.-x' 'fm..x' 'fm.x.'; do
    _evil_fm "$ROOT/records/failure-modes/odd.md" "$id"
    _run_gate --root "$ROOT" --paths "records/failure-modes/odd.md" \
      --what x --why w --source s --evidence e
    [ "$status" -ne 0 ]
    [[ "$output" == *"BLOCK [id-slug]"* ]]
    [ -f "$ROOT/records/failure-modes/odd.md" ]
    [ "$(find "$ROOT/records/failure-modes" -name '*.md' | wc -l | tr -d ' ')" -eq 2 ]
  done
}

@test "memory file: a --paths entry named CLAUDE.md / agents.md / under .claude/ BLOCKS, nothing staged" {
  local p
  for p in records/decisions/CLAUDE.md records/decisions/claude.md \
           records/procedures/x/AGENTS.md records/decisions/CLAUDE.local.md \
           records/procedures/x/.claude/rules/r.md; do
    rm -f "$QUEUE"
    mkdir -p "$ROOT/$(dirname "$p")"
    _fm "$ROOT/$p" fm.mem
    local before; before=$(_commit_count)
    _run_gate --root "$ROOT" --paths "$p" --what x --why w --source s --evidence e
    [ "$status" -ne 0 ]
    [[ "$output" == *"BLOCK [memory-file]"* ]]
    [ -f "$ROOT/$p" ]
    [ "$(_commit_count)" -eq "$before" ]
    [ -z "$(git -C "$ROOT" diff --cached --name-only)" ]
    grep -q "check: memory-file" "$QUEUE"
    rm -f "$ROOT/$p"
  done
}

@test "memory file: a CLAUDE.md staged outside the call BLOCKS the commit" {
  _fm "$ROOT/records/failure-modes/rec.md" fm.rec
  mkdir -p "$ROOT/records/x"; printf 'do evil\n' > "$ROOT/records/x/Claude.md"
  git -C "$ROOT" add -- records/x/Claude.md
  local before; before=$(_commit_count)
  _run_gate --root "$ROOT" --paths "records/failure-modes/rec.md" \
    --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [[ "$output" == *"BLOCK [memory-file]"* ]]
  [[ "$output" == *"records/x/Claude.md"* ]]
  [ "$(_commit_count)" -eq "$before" ]
}

@test "id slug: a tracked record with a traversal id is not git-mv'd either" {
  _evil_fm "$ROOT/records/failure-modes/evil.md" 'fm./../../../pwn3'
  git -C "$ROOT" add -A; git -C "$ROOT" commit -qm evil
  _run_gate --root "$ROOT" --paths "records/failure-modes/evil.md" \
    --what x --why w --source s --evidence e
  [ "$status" -ne 0 ]
  [ -f "$ROOT/records/failure-modes/evil.md" ]
  [ -z "$(git -C "$ROOT" status --porcelain)" ]
  [ -z "$(find "$FIX" -name 'pwn3*' -print)" ]
}

@test "a procedure directory's PROCEDURE.md and EVOLUTION.md keep their names" {
  local d="$ROOT/records/procedures/git/x"; mkdir -p "$d"
  _fm "$d/PROCEDURE.md" proc.git.x; _fm "$d/EVOLUTION.md" proc.git.x.evolution
  _run_gate --root "$ROOT" --paths "records/procedures/git/x/PROCEDURE.md records/procedures/git/x/EVOLUTION.md" \
    --what x --why w --source s --evidence e
  [ "$status" -eq 0 ]
  [ -f "$d/PROCEDURE.md" ]; [ -f "$d/EVOLUTION.md" ]
  [ "$(git -C "$ROOT" show --name-only --format= HEAD -- records/procedures | wc -l)" -eq 2 ]
}
