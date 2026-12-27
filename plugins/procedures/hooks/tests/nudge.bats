#!/usr/bin/env bats
# nudge.sh prints the skills reminder and, after it, record hints from
# scripts/record-hints.sh. These tests pin: a prompt sharing words with a
# record lists that record; a prompt sharing nothing adds no hint lines; one
# shared word is not enough; the hint cap holds; and every failure of the hint
# lookup leaves the reminder line alone and exits 0; a prompt delivered by Laze
# is matched on the person's words, not on the memory text in front of them.
#
# Run: bats hooks/tests/nudge.bats

bats_require_minimum_version 1.5.0
load helpers/common

REMINDER="Available: /how-do-i (how to do something, a fact or a past decision: ask before you act), /adherence-check (finished-work review)."

setup() {
  clear_gate_switches
  HOOK="$BATS_TEST_DIRNAME/../nudge.sh"
  export HOME="$BATS_TEST_TMPDIR/home"
  mkdir -p "$HOME"
  export GATE_ESCAPE_LOG="$BATS_TEST_TMPDIR/gate-escape.jsonl"
  ROOT="$BATS_TEST_TMPDIR/root"
  mkdir -p "$ROOT/records/solutions" "$ROOT/records/decisions"
  export CODEX_STORE_ROOTS="$ROOT"
  unset CODEX_RECORDS_DIR RECORD_HINTS_MAX RECORD_HINTS_MIN_TERMS RECORD_HINTS_TIMEOUT

  cat > "$ROOT/records/solutions/poller-conflict.md" <<'EOF'
---
id: sol.telegram-poller-conflict
kind: solution
date: 2026-08-01
keywords: [telegram, poller, "409"]
links: {}
status: active
description: Two telegram pollers on one bot token return 409 conflicts; kill the orphan.
---
# Body
EOF
  cat > "$ROOT/records/decisions/release-titles.md" <<'EOF'
---
id: dec.release-titles
kind: decision
date: 2026-08-02
keywords: [release, versioning]
links: {}
status: active
description: The squash title drives the release bump.
---
# Body
EOF
}

prompt_json() { jq -nc --arg p "$1" '{session_id:"s1", hook_event_name:"UserPromptSubmit", prompt:$p}'; }

@test "a prompt sharing words with a record lists it after the reminder" {
  run --separate-stderr bash "$HOOK" <<<"$(prompt_json 'the telegram poller keeps getting 409 conflicts')"
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "$REMINDER" ]
  [[ "${lines[1]}" == "Related records (ask /how-do-i, or open one with grep -rl"* ]]
  [ "${lines[2]}" = "  sol.telegram-poller-conflict — Two telegram pollers on one bot token return 409 conflicts; kill the orphan." ]
  [ "${#lines[@]}" -eq 3 ]
}

@test "a prompt sharing no words with any record prints only the reminder" {
  run --separate-stderr bash "$HOOK" <<<"$(prompt_json 'please summarise yesterday standup notes')"
  [ "$status" -eq 0 ]
  [ "$output" = "$REMINDER" ]
}

@test "one shared word is not enough for a hint" {
  run --separate-stderr bash "$HOOK" <<<"$(prompt_json 'what is the weather in telegram land')"
  [ "$status" -eq 0 ]
  [ "$output" = "$REMINDER" ]
}

@test "stopwords and short words never count as shared words" {
  # Each prompt shares "telegram" plus one word the record also holds; were
  # "409" (3 chars) or "should" (a stopword) counted, it would be 2 words.
  printf -- '---\nid: sol.should-telegram\ndescription: you should restart telegram\n---\n' \
    > "$ROOT/records/solutions/should.md"
  run --separate-stderr bash "$HOOK" <<<"$(prompt_json 'telegram 409')"
  [ "$status" -eq 0 ]
  [ "$output" = "$REMINDER" ]
  run --separate-stderr bash "$HOOK" <<<"$(prompt_json 'telegram should')"
  [ "$status" -eq 0 ]
  [ "$output" = "$REMINDER" ]
}

@test "hints are capped at RECORD_HINTS_MAX records" {
  for i in 1 2 3 4 5 6 7; do
    printf -- '---\nid: sol.cap-%s\nkeywords: [alpha, gamma, delta]\ndescription: alpha gamma delta record %s\n---\n' "$i" "$i" \
      > "$ROOT/records/solutions/cap-$i.md"
  done
  run --separate-stderr bash "$HOOK" <<<"$(prompt_json 'alpha gamma delta')"
  [ "$status" -eq 0 ]
  [ "$(printf '%s\n' "$output" | grep -c '^  sol\.cap-')" -eq 5 ]
  RECORD_HINTS_MAX=2 run --separate-stderr bash "$HOOK" <<<"$(prompt_json 'alpha gamma delta')"
  [ "$(printf '%s\n' "$output" | grep -c '^  sol\.cap-')" -eq 2 ]
}

@test "a missing knowledge root fails open: reminder only, exit 0" {
  export CODEX_STORE_ROOTS="$BATS_TEST_TMPDIR/does-not-exist"
  run --separate-stderr bash "$HOOK" <<<"$(prompt_json 'the telegram poller keeps getting 409 conflicts')"
  [ "$status" -eq 0 ]
  [ "$output" = "$REMINDER" ]
}

@test "an unreadable record file fails open: the other records still match, exit 0" {
  skip_if_root
  chmod 000 "$ROOT/records/decisions/release-titles.md"
  run --separate-stderr bash "$HOOK" <<<"$(prompt_json 'the telegram poller keeps getting 409 conflicts')"
  chmod 644 "$ROOT/records/decisions/release-titles.md"
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "$REMINDER" ]
  [ "${lines[2]}" = "  sol.telegram-poller-conflict — Two telegram pollers on one bot token return 409 conflicts; kill the orphan." ]
}

@test "the hint block never exceeds a header plus RECORD_HINTS_MAX lines" {
  for i in 1 2 3 4 5 6 7; do
    printf -- '---\nid: sol.cap-%s\nkeywords: [alpha, gamma, delta]\ndescription: alpha gamma delta record %s\n---\n' "$i" "$i" \
      > "$ROOT/records/solutions/cap-$i.md"
  done
  run --separate-stderr bash "$HOOK" <<<"$(prompt_json 'alpha gamma delta')"
  [ "$status" -eq 0 ]
  [ "${#lines[@]}" -eq 7 ]   # reminder + header + 5 hints
}

@test "a broken hint script fails open: reminder only, exit 0" {
  PLUGIN="$BATS_TEST_TMPDIR/plugin"
  mkdir -p "$PLUGIN/hooks" "$PLUGIN/scripts"
  cp -R "$BATS_TEST_DIRNAME/../nudge.sh" "$BATS_TEST_DIRNAME/../lib" "$PLUGIN/hooks/"
  printf 'echo partial-output\nexit 3\n' > "$PLUGIN/scripts/record-hints.sh"
  run --separate-stderr bash "$PLUGIN/hooks/nudge.sh" <<<"$(prompt_json 'the telegram poller keeps getting 409 conflicts')"
  [ "$status" -eq 0 ]
  [ "$output" = "$REMINDER" ]
}

@test "a hint lookup slower than RECORD_HINTS_TIMEOUT is dropped: reminder only, exit 0" {
  command -v timeout >/dev/null 2>&1 || command -v gtimeout >/dev/null 2>&1 || skip "no timeout/gtimeout"
  PLUGIN="$BATS_TEST_TMPDIR/plugin"
  mkdir -p "$PLUGIN/hooks" "$PLUGIN/scripts"
  cp -R "$BATS_TEST_DIRNAME/../nudge.sh" "$BATS_TEST_DIRNAME/../lib" "$PLUGIN/hooks/"
  printf 'sleep 5\necho late-hint\n' > "$PLUGIN/scripts/record-hints.sh"
  RECORD_HINTS_TIMEOUT=1 run --separate-stderr bash "$PLUGIN/hooks/nudge.sh" <<<"$(prompt_json 'anything at all')"
  [ "$status" -eq 0 ]
  [ "$output" = "$REMINDER" ]
}

@test "a subagent prompt gets neither the reminder nor hints" {
  run --separate-stderr bash "$HOOK" <<<"$(jq -nc '{session_id:"s1", agent_id:"a1", prompt:"telegram poller 409 conflicts"}')"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

# --- prompts delivered by Laze ----------------------------------------------

QUESTION='the telegram poller keeps getting 409 conflicts'

# Shares three words with dec.release-titles, so it is hinted if memory counts.
MEMORY="[Laze memory: the person you are talking to and your own craft]

- The squash title drives the release bump.

[End of Laze memory]"

FILE_MEMORY='[Laze memory, shown because this session has not seen it as it is now]

## MEMORY.md of this conversation
- The squash title drives the release bump.

[End of Laze memory. Read a file with `laze memory get <file>`.]'

laze_message() { printf '[message_%s] Robin in #garden:\n%s\nAnswer with: laze reply message_%s "<your answer>"\n' "$1" "$2" "$1"; }

LAZE_INTRO='A message reached you in Laze, where you are Fern:'
LAZE_OUTRO='Answer each with `laze reply`. Laze hands you the next messages on its own.
Keep the turn free: anything over 20 seconds runs in the background, then end the turn.'

hints_for() { bash "$HOOK" <<<"$(prompt_json "$1")"; }

@test "laze: a memory block in front gives the same hints as the bare question" {
  bare="$(hints_for "$QUESTION")"
  [[ "$bare" == *"sol.telegram-poller-conflict"* ]]
  run hints_for "$LAZE_INTRO

$MEMORY

$(laze_message a1 "$QUESTION")

$LAZE_OUTRO"
  [ "$status" -eq 0 ]
  [ "$output" = "$bare" ]
}

@test "laze: two memory blocks in front give the same hints as the bare question" {
  run hints_for "$LAZE_INTRO

$FILE_MEMORY

$MEMORY

$(laze_message a1 "$QUESTION")

$LAZE_OUTRO"
  [ "$status" -eq 0 ]
  [ "$output" = "$(hints_for "$QUESTION")" ]
}

@test "laze: two messages are both matched, the memory between them is not" {
  printf -- '---\nid: sol.compost\ndescription: turn the compost heap weekly\n---\n' \
    > "$ROOT/records/solutions/compost.md"
  run hints_for "2 messages reached you in Laze, where you are Fern:

$MEMORY

$(laze_message a1 "$QUESTION")
$MEMORY

$(laze_message b2 'who will turn the compost heap')

$LAZE_OUTRO"
  [ "$status" -eq 0 ]
  [[ "$output" == *"sol.telegram-poller-conflict"* ]]
  [[ "$output" == *"sol.compost"* ]]
  [[ "$output" != *"dec.release-titles"* ]]
}

@test "laze: the header and harness lines alone match no record" {
  printf -- '---\nid: sol.laze-reply\ndescription: answer each laze message with a reply, keep the turn free, in the garden\n---\n' \
    > "$ROOT/records/solutions/laze-reply.md"
  run hints_for "$LAZE_INTRO

$(laze_message a1 'good morning')

$LAZE_OUTRO"
  [ "$status" -eq 0 ]
  [ "$output" = "$REMINDER" ]
}

@test "laze: an unclosed memory block leaves the whole prompt matched" {
  open="${MEMORY%"[End of Laze memory]"}"
  run hints_for "$open
$(laze_message a1 "$QUESTION")"
  [ "$status" -eq 0 ]
  [[ "$output" == *"sol.telegram-poller-conflict"* ]]
  [[ "$output" == *"dec.release-titles"* ]]
  # A later closed block must not close the open one over the first message.
  run hints_for "$open
$(laze_message a1 "$QUESTION")
$MEMORY
$(laze_message b2 'good morning')"
  [[ "$output" == *"sol.telegram-poller-conflict"* ]]
}

@test "laze: a prompt without the markers keeps lines that look like harness lines" {
  run hints_for "Keep the turn free: $QUESTION"
  [ "$status" -eq 0 ]
  [ "$output" = "$(hints_for "$QUESTION")" ]
}
