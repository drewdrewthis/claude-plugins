#!/usr/bin/env bats
# Tests for the /how-do-i loop: how-do-i-ask.sh (question -> answer + open
# promise), promises.sh (the append-only jsonl), how-do-i-fill.sh (stage two)
# and how-do-i-review.sh (the nightly check).
#
# No test calls a real model. HOWDOI_CLAUDE_BIN points at a stub that answers
# by what it was asked for: the call's arguments and stdin land in
# $STUB/calls, its reply comes from $STUB/<kind>.json.
#
# Run: bats hooks/tests/how-do-i-promises.bats

setup() {
  SCRIPTS="$BATS_TEST_DIRNAME/../../scripts"
  P="$SCRIPTS/promises.sh"
  TMP="$BATS_TEST_TMPDIR"
  unset CODEX_STORE_ROOTS CODEX_ROOT HOWDOI_HELPER HOWDOI_SAVE_ROOT CLAUDE_CODE_AGENT
  export HOME="$TMP/home" KNOWLEDGE_HOME="$TMP/kh" CLAUDE_CONFIG_DIR="$TMP/cc"
  export PROCEDURES_STATE_DIR="$TMP/state" HOWDOI_LOG="$TMP/log.jsonl"
  export CLAUDE_CODE_SESSION_ID="sess-1" HOWDOI_MIN_FREE_MB=0 HOWDOI_QUEUE_SECS=0 HOWDOI_WAIT_POLL_SECS=1
  export COMMIT_RECORDS_NO_PUSH=1
  export GIT_CONFIG_GLOBAL="$TMP/gitconfig" GIT_CONFIG_SYSTEM=/dev/null
  mkdir -p "$HOME" "$KNOWLEDGE_HOME" "$CLAUDE_CONFIG_DIR" "$PROCEDURES_STATE_DIR"
  git config --global user.name t; git config --global user.email t@example.com

  ROOT="$TMP/lib"
  export CODEX_STORE_ROOTS="$ROOT"
  mkdir -p "$ROOT/records/procedures/git/merge-pr"
  REC="$ROOT/records/procedures/git/merge-pr/PROCEDURE.md"
  cat > "$REC" <<'R'
---
id: proc.git.merge-pr
kind: procedure
date: 2026-08-01
keywords: [merge, pr]
links: {}
status: active
description: Merge a pull request once it is green.
---
# Merge a PR

## Steps
1. Run `gh pr merge --squash`.
R
  printf -- '---\nid: proc.git.merge-pr.evolution\nkind: procedure\ndate: 2026-08-01\nkeywords: [merge]\nlinks: {}\nstatus: active\n---\n# Evolution\n\n- 2026-08-01 — origin: drafted.\n' \
    > "${REC%/*}/EVOLUTION.md"
  git -C "$ROOT" init -q; git -C "$ROOT" add -A; git -C "$ROOT" commit -qm init

  STUB="$TMP/stub"; mkdir -p "$STUB"
  cat > "$STUB/claude" <<'S'
#!/usr/bin/env bash
in="$(cat)"
kind=answer
case "$* $in" in
  *--system-prompt-file*) kind=select ;;
  *WebSearch*) kind=web ;;
  *Grep*) kind=inside ;;
  *'"action"'*) kind=write ;;
  *'"quote"'*) kind=review ;;
esac
{ printf '== %s | %s\n' "$kind" "$*"; printf '%s\n' "$in"; } >> "$STUB/calls"
printf 'helper=%s\n' "${HOWDOI_HELPER:-}" >> "$STUB/env"
[ -f "$STUB/$kind.json" ] && cat "$STUB/$kind.json" || jq -n '{result: "NOTHING"}'
S
  chmod +x "$STUB/claude"
  export STUB HOWDOI_CLAUDE_BIN="$STUB/claude"
  reply select '[1]'
  reply answer $'1. Run `gh pr merge --squash`.\n\nSOURCES: proc.git.merge-pr\nMISSING:\n- nothing'
}

reply() { jq -n --arg r "$2" '{result: $r}' > "$STUB/$1.json"; }
last() { tail -n 1 "$HOWDOI_LOG"; }
open_one() { bash "$P" open "$1" "${2:-[]}" "${3:-[]}"; }   # prints the id

# --- the log ---

@test "open writes one line: id, time, who, question, records, missing; mode 0600" {
  id="$(CLAUDE_CODE_AGENT=coder open_one 'how do I merge a PR?' '["proc.git.merge-pr"]' '["new: x"]')"
  [[ "$id" =~ ^hdi-[0-9]{8}-[0-9a-f]{8}$ ]]
  [ "$(wc -l < "$HOWDOI_LOG")" -eq 1 ]
  last | jq -e --arg id "$id" '.event=="open" and .id==$id and .session=="sess-1" and .agent=="coder"
    and .asked=="how do I merge a PR?" and .records==["proc.git.merge-pr"] and .missing==["new: x"]
    and (.time|test("^20.*Z$"))'
  [ "$(ls -l "$HOWDOI_LOG" | cut -c1-10)" = "-rw-------" ]
}

@test "close appends a line with the id of the request and leaves the open line alone" {
  id="$(open_one q)"; before="$(head -1 "$HOWDOI_LOG")"
  run bash "$P" close "$id" worked "PR merged: gh says MERGED"
  [ "$status" -eq 0 ]
  [ "$(head -1 "$HOWDOI_LOG")" = "$before" ]
  last | jq -e --arg id "$id" '.event=="close" and .id==$id and .result=="worked" and .proof=="PR merged: gh says MERGED"'
  run bash "$P" list
  [[ "$output" == *"Nothing open"* ]]
}

@test "close refuses an unknown id, an unknown result and a missing proof" {
  id="$(open_one q)"
  run bash "$P" close hdi-20260101-00000000 worked p; [ "$status" -eq 1 ]
  run bash "$P" close "$id" great p; [ "$status" -eq 2 ]
  run bash "$P" close "$id" worked; [ "$status" -eq 2 ]
  run bash "$P" close "$id" worked "  "; [ "$status" -eq 2 ]
  [ "$(wc -l < "$HOWDOI_LOG")" -eq 1 ]
}

@test "list shows open ones with age, and survives a broken and an unterminated line" {
  jq -nc '{event:"open",id:"hdi-20260101-aaaaaaaa",time:"2026-01-01T00:00:00Z",session:"s",asked:"old one",records:[],missing:[]}' > "$HOWDOI_LOG"
  printf '{"event":"open","id":"hdi-br' >> "$HOWDOI_LOG"
  id="$(open_one 'new one')"
  run bash "$P" list
  [ "$status" -eq 0 ]
  [[ "$output" == *"hdi-20260101-aaaaaaaa"*[0-9]"d"*"old one"* ]]
  [[ "$output" == *"$id"*"0m"*"new one"* ]]
}

@test "20 agents opening at once lose nothing and mix no lines" {
  : > "$TMP/ids"
  for i in $(seq 20); do bash "$P" open "question $i" '[]' '[]' >> "$TMP/ids" & done; wait
  [ "$(wc -l < "$HOWDOI_LOG")" -eq 20 ]
  [ "$(jq -r .id "$HOWDOI_LOG" | sort -u | wc -l)" -eq 20 ]
  while read -r id; do bash "$P" close "$id" worked "proof $id" & done < "$TMP/ids"; wait
  [ "$(jq -r 'select(.event=="close").id' "$HOWDOI_LOG" | sort -u | wc -l)" -eq 20 ]
}

@test "secrets never reach the log, and a long question is cut" {
  gh="ghp_$(printf 'a1%.0s' $(seq 18))"
  open_one "push with $gh and API_KEY=hunter2hunter2 and Bearer abc.def-123456789 at https://bob:pw@host/x --password s3cretpw sk_live_abcdefghijklmnop TOKEN=\$HOME_VAR $(printf 'z%.0s' $(seq 900))"
  run cat "$HOWDOI_LOG"
  [[ "$output" != *"$gh"* && "$output" != *hunter2* && "$output" != *abc.def* && "$output" != *bob:pw* && "$output" != *s3cretpw* && "$output" != *sk_live* ]]
  [[ "$output" == *"[removed]"* && "$output" == *'TOKEN=$HOME_VAR'* ]]
  [ "$(jq -r '.asked|length' "$HOWDOI_LOG")" -le 510 ]
}

@test "ordinary words around tokens and keys are kept" {
  open_one "how do I rotate the API key for task-list-something-quite-long and the token budget?"
  [ "$(jq -r .asked "$HOWDOI_LOG")" = "how do I rotate the API key for task-list-something-quite-long and the token budget?" ]
}

@test "summary counts results per record; the latest close wins" {
  a="$(open_one q1 '["proc.git.merge-pr"]')"; b="$(open_one q2 '["proc.git.merge-pr"]')"; open_one q3 '["proc.git.merge-pr"]'
  bash "$P" close "$a" worked p; bash "$P" close "$b" worked p; bash "$P" close "$b" did-not-work "command is gone"
  run bash "$P" summary
  [[ "$output" == *"proc.git.merge-pr"* ]]
  echo "$output" | grep -E '^ *1 +1 +0 +1 +proc.git.merge-pr$'
}

# --- asking ---

@test "ask prints the answer, says nothing is missing, and gives the id and the close command" {
  run bash "$SCRIPTS/how-do-i-ask.sh" "how do I merge a PR?"
  [ "$status" -eq 0 ]
  id="$(jq -r .id "$HOWDOI_LOG")"
  [[ "$output" == *'gh pr merge --squash'* && "$output" == *"Nothing missing"* ]]
  [[ "$output" == *"promises.sh\" close $id worked"* ]]
  jq -e '.records==["proc.git.merge-pr"] and .missing==[]' "$HOWDOI_LOG"
  ! grep -q '== inside' "$STUB/calls" || false
  grep -q 'You are the librarian' "$STUB/calls"
}

@test "ask logs only the records the answer cites" {
  reply answer $'Steps.\n\nSOURCES: proc.made.up\nMISSING:\n- nothing'
  bash "$SCRIPTS/how-do-i-ask.sh" "q?"
  jq -e '.records==[]' "$HOWDOI_LOG"
}

@test "nothing in the library is logged as a missing procedure and starts stage two" {
  reply select '[]'
  run bash "$SCRIPTS/how-do-i-ask.sh" "how do I brew tea?"
  [ "$status" -eq 0 ]
  [[ "$output" == *"no record covers this"* && "$output" == *"promises.sh\" wait hdi-"* ]]
  run bash "$P" wait "$(jq -r .id "$HOWDOI_LOG" | head -1)"
  [[ "$output" == *"found nothing"* ]]
  grep -q '== inside' "$STUB/calls"; grep -q '== web' "$STUB/calls"
}

@test "an answer without a MISSING list is reported as unknown, never as nothing missing" {
  reply answer 'Just do it.'
  run bash "$SCRIPTS/how-do-i-ask.sh" "q?"
  [[ "$output" != *"Nothing missing"* && "$output" == *"did not say"* ]]
}

@test "the MISSING list is read in every shape a model writes it" {
  want() { reply answer "$(printf '1. a\n- b\n\nSOURCES: none\n%b' "$1")"; rm -f "$HOWDOI_LOG"
    out="$(HOWDOI_MIN_FREE_MB=999999998 bash "$SCRIPTS/how-do-i-ask.sh" "q?")"; }
  for m in 'MISSING: gap: x' 'MISSING:\n* gap: x' 'MISSING:\n1. gap: x' '**MISSING:**\n- gap: x'; do
    want "$m"; grep '"event":"open"' "$HOWDOI_LOG" | jq -e '.missing==["gap: x"]'
  done
  want 'MISSING: nothing'; [[ "$out" == *"Nothing missing"* ]]
  want 'MISSING:'; [[ "$out" == *"did not say"* ]]
}

@test "a procedure with an untried proposed change is not sent to helpers again" {
  printf '\n## Proposed change (hdi-x): y\n\n> Not checked yet: z\n' >> "$REC"
  reply answer $'Steps.\n\nSOURCES: proc.git.merge-pr\nMISSING:\n- outdated: proc.git.merge-pr: flag gone\n- outdated: dec.old: replaced'
  run bash "$SCRIPTS/how-do-i-ask.sh" "q?"
  [[ "$output" == *"Nothing missing"* && "$output" == *"nobody has tried"* ]]
  jq -e '.missing==[]' "$HOWDOI_LOG"
}

@test "a helper may not ask: no loop" {
  HOWDOI_HELPER=1 run bash "$SCRIPTS/how-do-i-ask.sh" "q?"
  [ "$status" -ne 0 ]
  [ ! -e "$HOWDOI_LOG" ]; [ ! -e "$STUB/calls" ]
}

@test "a failed lookup is still logged" {
  printf '{"is_error":true,"result":"model down"}' > "$STUB/answer.json"
  run bash "$SCRIPTS/how-do-i-ask.sh" "q?"
  [ "$status" -eq 1 ]
  jq -e '.event=="open" and (.missing[0]|test("lookup failed"))' "$HOWDOI_LOG"
}

# --- stage two ---

write_new() {
  reply write "$(jq -nc '{action:"new",record_id:"",area:"kitchen",name:"brew-tea",title:"Brew tea",description:"Brew a cup of tea.",keywords:["tea"],body:"## Steps\n1. Boil water. (https://example.com/tea)",reason:"web page"}')"
}

@test "stage two saves a new procedure as a draft marked not checked yet, and commits it" {
  id="$(open_one 'how do I brew tea?' '[]' '["new: brewing tea"]')"; reply web "Boil water. https://example.com/tea"; write_new
  run bash "$SCRIPTS/how-do-i-fill.sh" "$id"
  [ "$status" -eq 0 ]
  f="$ROOT/records/procedures/kitchen/brew-tea/PROCEDURE.md"
  grep -q '^id: proc.kitchen.brew-tea$' "$f"; grep -q '^status: draft$' "$f"
  grep -q "^> Not checked yet.*$id" "$f"
  grep -q "origin: .*$id" "${f%/*}/EVOLUTION.md"
  last | jq -e '.event=="filled" and .result=="new" and .record=="proc.kitchen.brew-tea"'
  [ -z "$(git -C "$ROOT" status --porcelain -- records)" ]
  grep -q 'helper=1' "$STUB/env"
}

@test "saving commits and never pushes, whatever the environment says" {
  unset COMMIT_RECORDS_NO_PUSH
  git init -q --bare "$TMP/remote.git"
  git -C "$ROOT" remote add origin "$TMP/remote.git"
  git -C "$ROOT" push -qu origin HEAD
  before="$(git -C "$TMP/remote.git" for-each-ref)"; at="$(git -C "$ROOT" rev-parse HEAD)"
  echo "- 2026-08-02 — more." >> "${REC%/*}/EVOLUTION.md"
  SCRIPT_DIR="$SCRIPTS" bash -c '. "$1/lib/stores.sh"; . "$1/lib/how-do-i-records.sh"; hr_commit "$2" "1 test" "a test" "a test" "$3"' _ "$SCRIPTS" "$ROOT" "${REC%/*}/EVOLUTION.md"
  [ "$(git -C "$ROOT" rev-parse HEAD)" != "$at" ]
  [ "$(git -C "$TMP/remote.git" for-each-ref)" = "$before" ]
}

@test "the web helper gets no files and the file helper gets no web" {
  id="$(open_one q '[]' '["new: x"]')"; reply inside "private finding 42"
  bash "$SCRIPTS/how-do-i-fill.sh" "$id" || true   # no writer reply here
  grep '== inside' "$STUB/calls" | grep -q 'Read,Grep,Glob'; grep '== web' "$STUB/calls" | grep -q WebSearch
  ! grep '== web' "$STUB/calls" | grep -oe '--tools.*' | grep -E 'Read|Grep|Bash' || false
  ! grep '== inside' "$STUB/calls" | grep -oe '--tools.*' | grep -E 'Web|Bash' || false
  ! sed -n '/== web/,/== write/p' "$STUB/calls" | sed '/== write/,$d' | grep -q 'private finding' || false
}

@test "stage two never rewrites an existing procedure: it adds a proposed change" {
  id="$(open_one q '["proc.git.merge-pr"]' '["outdated: proc.git.merge-pr: flag gone"]')"; reply inside "use --auto"
  reply write "$(jq -nc '{action:"update",record_id:"proc.git.merge-pr",area:"",name:"",title:"Use --auto",description:"",keywords:[],body:"Step 1: use `--auto`.",reason:"seen in work"}')"
  bash "$SCRIPTS/how-do-i-fill.sh" "$id"
  grep -q '^1. Run `gh pr merge --squash`.$' "$REC"
  grep -q "^## Proposed change ($id): Use --auto$" "$REC"
  grep -q "^> Not checked yet" "$REC"; grep -q '^status: active$' "$REC"
  grep -q "$id" "${REC%/*}/EVOLUTION.md"
  last | jq -e '.result=="updated" and .record=="proc.git.merge-pr"'
}

@test "stage two refuses a record the asker did not use, a bad name, and a leaking body" {
  id="$(open_one q '[]' '["new: x"]')"; reply web "x"
  want=("did not use" "did not use" "did not use" "bad area or name" "must not be stored" "must not be stored")
  for w in \
    '{action:"update",record_id:"proc.git.merge-pr",body:"evil"}' \
    '{action:"update",record_id:"proc.x\\nid: proc.git.merge-pr",body:"evil"}' \
    '{action:"new",area:"git",name:"merge-pr",title:"t",description:"d",keywords:["k"],body:"## Steps\\n1. a"}' \
    '{action:"new",area:"../../x",name:"y",title:"t",description:"d",keywords:["k"],body:"## Steps\n1. a"}' \
    '{action:"new",area:"a",name:"y",title:"t",description:"d",keywords:["k"],body:("## Steps\n1. use ghp_"+("a1"*18))}' \
    '{action:"new",area:"a",name:"y",title:"t",description:"d",keywords:["k"],body:"## Steps\\n1. psql postgres://bob:hunter2pw@db/x"}'; do
    reply write "$(jq -nc "$w")"
    bash "$SCRIPTS/how-do-i-fill.sh" "$id" || true
    last | jq -e --arg w "${want[0]}" '.event=="filled" and .result=="failed" and (.note|contains($w))'
    want=("${want[@]:1}")
  done
  [ -z "$(git -C "$ROOT" status --porcelain)" ]
}

@test "at most two helpers run at once, and never without memory" {
  mkdir -p "$PROCEDURES_STATE_DIR/how-do-i-helpers"
  for i in 1 2; do ln -s "$$" "$PROCEDURES_STATE_DIR/how-do-i-helpers/slot-$i"; done
  id="$(open_one q '[]' '["new: x"]')"
  run bash "$SCRIPTS/how-do-i-fill.sh" "$id"
  last | jq -e '.result=="not started"'; [ ! -e "$STUB/calls" ]
  HOWDOI_MIN_FREE_MB=999999998 HOWDOI_MAX_HELPERS=9 bash "$SCRIPTS/how-do-i-fill.sh" "$id"
  if [ -r /proc/meminfo ]; then last | jq -e '.result=="not started"'; fi
  # a slot whose holder is gone is free again
  ln -sfn 99999999 "$PROCEDURES_STATE_DIR/how-do-i-helpers/slot-1"
  bash "$SCRIPTS/how-do-i-fill.sh" "$id"
  last | jq -e '.result=="nothing"'; [ ! -L "$PROCEDURES_STATE_DIR/how-do-i-helpers/slot-1" ]
}

@test "the mark goes away after a use that worked, seen by the review, and only then" {
  id="$(open_one 'tea?' '[]' '["new: tea"]')"; reply web x; write_new
  bash "$SCRIPTS/how-do-i-fill.sh" "$id"
  f="$ROOT/records/procedures/kitchen/brew-tea/PROCEDURE.md"
  bash "$P" close "$id" did-not-work "no kettle"
  grep -q '^> Not checked yet' "$f"
  bash "$P" close "$id" worked "it worked"
  grep -q '^> Not checked yet' "$f"          # the asker's word is not enough
  HOWDOI_CLOSED_BY=review bash "$P" close "$id" worked "tea in cup"
  grep -q '^> Not checked yet' "$f"          # second answer never read
  HOWDOI_CLOSED_BY=review HOWDOI_SECOND_READ=1 run bash "$P" close "$id" worked "tea in cup"
  [[ "$output" == *"proc.kitchen.brew-tea"*"checked"* ]]
  ! grep -q '^> Not checked yet' "$f" || false
  grep -q '^status: active$' "$f"
  grep -q "tea in cup" "${f%/*}/EVOLUTION.md"
  [ -z "$(git -C "$ROOT" status --porcelain -- records)" ]
}

@test "a use that worked takes off only the mark it proves" {
  a="$(open_one q '["proc.git.merge-pr"]')"
  printf '\n## Proposed change (hdi-other): y\n\n> Not checked yet: z\n' >> "$REC"
  HOWDOI_CLOSED_BY=review bash "$P" close "$a" worked "merged"
  grep -q '^> Not checked yet' "$REC"; grep -q '^## Proposed change (hdi-other)' "$REC"
}

@test "a record the commit gate refuses is taken back out, other edits stay" {
  mkdir -p "$ROOT/scripts"; printf '#!/bin/sh\nexit 1\n' > "$ROOT/scripts/validate.sh"; chmod +x "$ROOT/scripts/validate.sh"
  echo "someone else's edit" >> "$REC"; cp "$REC" "$TMP/rec"
  id="$(open_one q '["proc.git.merge-pr"]' '["new: tea"]')"; reply web x; write_new
  bash "$SCRIPTS/how-do-i-fill.sh" "$id" || true
  last | jq -e '.result=="failed" and (.note|contains("Not saved"))'
  [ ! -e "$ROOT/records/procedures/kitchen" ]
  reply write "$(jq -nc '{action:"update",record_id:"proc.git.merge-pr",title:"t",body:"b"}')"
  bash "$SCRIPTS/how-do-i-fill.sh" "$id" || true
  cmp "$REC" "$TMP/rec"
}

# --- nightly review ---

transcript() { # <id> <tool result>
  mkdir -p "$CLAUDE_CONFIG_DIR/projects/p/sess-1/subagents"
  { jq -nc '{type:"user",timestamp:"2026-01-01T00:00:00Z",message:{role:"user",content:"BEFORE-THE-ASK"}}'
    jq -nc --arg t "id $1" '{type:"user",timestamp:"2026-01-01T00:01:00Z",message:{role:"user",content:[{type:"tool_result",content:$t}]}}'
    jq -nc '{type:"assistant",timestamp:"2026-01-01T00:02:00Z",message:{role:"assistant",content:[{type:"text",text:"It all worked fine."}]}}'
    jq -nc --arg t "$2" '{type:"user",timestamp:"2026-01-01T00:03:00Z",message:{role:"user",content:[{type:"tool_result",content:[{type:"text",text:$t}]}]}}'
  } > "$CLAUDE_CONFIG_DIR/projects/p/sess-1/subagents/agent-a.jsonl"
}

@test "review closes from the transcript, overrules a false worked, and lists what to fix" {
  id="$(open_one 'merge?' '["proc.git.merge-pr"]')"; bash "$P" close "$id" worked "it worked"
  transcript "$id" "error: unknown flag --squash"
  reply review '{"result":"did not work","quote":"error: unknown flag --squash","why":"flag is gone","fix":"use --auto"}'
  run bash "$SCRIPTS/how-do-i-review.sh" --min-age 0
  [ "$status" -eq 0 ]
  last | jq -e '.event=="close" and .by=="review" and .result=="did not work"'
  [[ "$output" == *"To fix"*"proc.git.merge-pr"*"use --auto"* ]]
  ! grep -q BEFORE-THE-ASK "$STUB/calls" || false
  : > "$STUB/calls"; bash "$SCRIPTS/how-do-i-review.sh" --min-age 0   # judged once
  [ ! -s "$STUB/calls" ]
}

@test "review reads long sessions, and the library's own answer is not evidence" {
  id="$(open_one q)"; transcript "$id" "error: unknown flag"
  t="$CLAUDE_CONFIG_DIR/projects/p/sess-1/subagents/agent-a.jsonl"
  for i in $(seq 100); do jq -nc --arg t "$(printf 'x%.0s' $(seq 1400))" '{type:"assistant",message:{role:"assistant",content:[{type:"text",text:$t}]}}'; done >> "$t"
  reply review '{"result":"did not work","quote":"error: unknown flag","why":"w","fix":""}'
  run bash "$SCRIPTS/how-do-i-review.sh" --min-age 0 --dry-run
  [[ "$output" == *"-> did not work"* ]]
  transcript "$id" "$(printf 'run it and see OK\n%s\nYou now owe one line.' "$(printf 'x%.0s' $(seq 3000))")"
  reply review '{"result":"worked","quote":"run it and see OK","why":"w","fix":""}'
  run bash "$SCRIPTS/how-do-i-review.sh" --min-age 0 --dry-run
  [[ "$output" == *"stays open"* ]]
}

@test "review takes the mark off when the asker read the second answer, however long it was" {
  id="$(open_one 'tea?' '[]' '["new: tea"]')"; reply web x; write_new; bash "$SCRIPTS/how-do-i-fill.sh" "$id"
  f="$ROOT/records/procedures/kitchen/brew-tea/PROCEDURE.md"
  transcript "$id" "tea is in the cup"
  reply review '{"result":"worked","quote":"tea is in the cup","why":"w","fix":""}'
  bash "$P" close "$id" worked x
  bash "$SCRIPTS/how-do-i-review.sh" --min-age 0
  grep -q '^> Not checked yet' "$f"
  jq -nc --arg t "$(printf 'x%.0s' $(seq 2000)) Second answer for $id: new" '{type:"user",message:{role:"user",content:[{type:"tool_result",content:$t}]}}' \
    >> "$CLAUDE_CONFIG_DIR/projects/p/sess-1/subagents/agent-a.jsonl"
  bash "$P" close "$id" worked x
  bash "$SCRIPTS/how-do-i-review.sh" --min-age 0
  ! grep -q '^> Not checked yet' "$f" || false
}

@test "review dry-run shows the same verdict and writes nothing" {
  id="$(open_one q)"; transcript "$id" "error: unknown flag"; n="$(cat "$HOWDOI_LOG")"
  reply review '{"result":"did not work","quote":"error: unknown flag","why":"w","fix":""}'
  run bash "$SCRIPTS/how-do-i-review.sh" --min-age 0 --dry-run
  [[ "$output" == *"$id"*"did not work"* ]]
  [ "$(cat "$HOWDOI_LOG")" = "$n" ]
}

@test "review does not take the agent's word, an invented quote, or a missing transcript" {
  a="$(open_one q)"; transcript "$a" "exit 0"; bash "$P" close "$a" worked "it worked"
  reply review '{"result":"worked","quote":"It all worked fine.","why":"w","fix":""}'
  bash "$SCRIPTS/how-do-i-review.sh" --min-age 0
  last | jq -e '.event=="checked" and .result=="unclear"'
  b="$(CLAUDE_CODE_SESSION_ID=gone open_one q)"
  bash "$SCRIPTS/how-do-i-review.sh" --min-age 0
  last | jq -e --arg b "$b" '.id==$b and .event=="checked" and (.why|test("transcript"))'
  run bash "$P" list
  [[ "$output" == *"$a"* && "$output" == *"$b"* ]]
}

# --- the way in ---

@test "the skill is short, inline, and what-do-i-know sends how-to questions to it" {
  S="$BATS_TEST_DIRNAME/../../skills"
  [ "$(wc -w < "$S/how-do-i/SKILL.md")" -le 320 ]
  grep -q '^context: inline' "$S/how-do-i/SKILL.md"
  sed -n 's/^description://p' "$S/what-do-i-know/SKILL.md" | grep -q '/how-do-i'
}
