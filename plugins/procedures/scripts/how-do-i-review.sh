#!/usr/bin/env bash
# how-do-i-review.sh — the nightly check of /how-do-i promises: did the answers
# really work? Run by hand or by whoever schedules it; it installs nothing.
# What to do with its lists: skills/how-do-i/references/review.procedure.md.
#
# Takes every promise nobody has reviewed since it last changed: open ones,
# failed ones, and "worked" ones, because agents say it worked when it did not.
# For each, reads that session's transcript from the question on, asks a model
# with no tools what happened, and closes it. The verdict only counts when its
# quote is really in the transcript, and "worked"/"changed" need the quote to
# come from a tool result, not from the agent's own words. Otherwise the promise
# is noted as unclear: an open or failed one stays as it was, a "worked" one is
# open again. A confirmed "worked" takes the "not checked yet" mark off the
# procedure.
#
# Usage: how-do-i-review.sh [--dry-run] [--limit N] [--min-age MINUTES]
#   --dry-run   same reading, same verdicts, nothing written
#   --limit     at most N promises, one model call each (default 20)
#   --min-age   leave younger ones alone, their work is still going (default 60)
# Env: HOWDOI_REVIEW_MODEL (default sonnet)

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROMISES="$SCRIPT_DIR/promises.sh"
PROMPT="$SCRIPT_DIR/../skills/how-do-i/references/review.prompt.md"
# shellcheck source=lib/headless.sh
source "$SCRIPT_DIR/lib/headless.sh"

DRY=false; LIMIT=20; MIN_AGE=60
while [ "$#" -gt 0 ]; do
    case "$1" in
        --dry-run) DRY=true; shift ;;
        --limit|--min-age)
            [[ "${2:-}" =~ ^[0-9]+$ ]] || { echo "how-do-i-review: $1 needs a number" >&2; exit 2; }
            [ "$1" = --limit ] && LIMIT="$2" || MIN_AGE="$2"
            shift 2 ;;
        -h|--help) sed -n '2,24p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "how-do-i-review: unknown flag: $1" >&2; exit 2 ;;
    esac
done

WORK="$(mktemp -d)"; trap 'cd /; rm -rf "$WORK"' EXIT
cd "$WORK" || exit 1
: > "$WORK/fix"; : > "$WORK/write"
TOOL="TOOL RESULT: "

# The transcript that shows the promise id first, from that line on, as text.
# Only the asker's own session counts: a later review also prints the id. A
# subagent shares its parent's session id, hence the subagents/ files.
excerpt() { # <id> <session>
    local base="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects" f hit best="" best_ts="" n ts
    [[ "$2" =~ ^[A-Za-z0-9._-]+$ ]] || return 1
    for f in "$base"/*/"$2.jsonl" "$base"/*/"$2"/subagents/*.jsonl; do
        [ -f "$f" ] || continue
        hit="$(grep -n -m1 -F -- "$1" "$f")" || continue
        n="${hit%%:*}"; ts="$(jq -r '.timestamp // "9"' <<<"${hit#*:}" 2>/dev/null)"
        if [ -z "$best" ] || [[ "$ts" < "$best_ts" ]]; then best="$f"; best_ts="$ts"; from="$n"; fi
    done
    [ -n "$best" ] || return 1
    # Looked for in the raw lines: the text below is cut per message.
    SECOND_READ=""; tail -n "+$from" "$best" > "$WORK/raw"
    grep -qF "Second answer for $1:" "$WORK/raw" && SECOND_READ=1
    jq -Rr --arg tool "$TOOL" 'fromjson? | .message? | objects | .role as $role | .content
        | if type == "string" then [{type: "text", text: .}] else . end | .[]? | objects
        | def cut: gsub("\n"; "\n  ") | .[:1500];
          if .type == "text" then "\($role | ascii_upcase): \(.text | cut)"
          elif .type == "tool_use" then "TOOL CALL: \(.input | tostring | cut)"
          elif .type == "tool_result" then
              (.content | if type == "array" then map(.text? // "") | join("\n") else tostring end)
              # What the library said is not evidence that it works.
              | (if test("You now owe one line|Second answer for hdi-") then "LIBRARY ANSWER: " else $tool end) + cut
          else empty end' "$WORK/raw" > "$WORK/full"
    # Not a pipe into head: jq would die of SIGPIPE on every long session.
    head -c 60000 "$WORK/full" | bash "$PROMISES" scrub
}

squash() { tr -s '[:space:]' ' '; }

record() { # <id> <result> <why> — a verdict that closes nothing
    local to="stays $NOW"
    [ "$NOW" != worked ] || to="said worked, no proof, open again"
    printf '%s  %s: %s\n' "$1" "$to" "$3"
    $DRY || jq -n --arg id "$1" --arg r "$2" --arg w "$3" \
        '{event: "checked", id: $id, result: $r, why: $w, by: "review"}' | bash "$PROMISES" add
}

COUNT=0
while IFS= read -r p; do
    [ -n "$p" ] || continue
    COUNT=$((COUNT + 1))
    id="$(jq -r .id <<<"$p")"; NOW="$(jq -r '.close.result // "open"' <<<"$p")"
    jq -r 'select((.filled.result // "") | IN("new", "updated") | not) | .id as $id | .open.missing[]?
        | "- \(.) (\($id))"' <<<"$p" >> "$WORK/write"
    if ! excerpt "$id" "$(jq -r '.open.session // ""' <<<"$p")" > "$WORK/text"; then
        record "$id" unclear "no transcript of that session shows this question"; continue
    fi
    if ! { cat "$PROMPT"; jq -r '"\nQuestion: \(.open.asked)\nRecords used: \(.open.records | join(", "))\nThe agent said: \(.close // {} | "\(.result // "nothing") \(.proof // "")")\n\n<transcript>"' <<<"$p"
           cat "$WORK/text"; echo "</transcript>"; } \
        | headless "${HOWDOI_REVIEW_MODEL:-sonnet}" "$WORK/reply.json" --tools ""; then
        printf '%s  skipped: the model call failed\n' "$id"; continue
    fi
    v="$(headless_json "$WORK/reply.json")"
    result="$(jq -r '.result // ""' <<<"$v")"; quote="$(jq -r '.quote // ""' <<<"$v" | squash | sed 's/^ //; s/ $//')"
    why="$(jq -r '.why // ""' <<<"$v")"; fix="$(jq -r '.fix // ""' <<<"$v" | squash)"
    case "$result" in
        worked|changed) awk -v t="$TOOL" 'index($0, t) == 1 { on = 1 } /^(USER|ASSISTANT|TOOL CALL|LIBRARY ANSWER): / { on = 0 } on' "$WORK/text" > "$WORK/evidence" ;;
        "did not work") cp "$WORK/text" "$WORK/evidence" ;;
        *) record "$id" unclear "${why:-no usable verdict}"; continue ;;
    esac
    if [ "${#quote}" -lt 4 ] || ! squash < "$WORK/evidence" | grep -qF -- "$quote"; then
        record "$id" unclear "said \"$result\", but its quote is not in a tool result"; continue
    fi
    printf '%s  %s -> %s: "%s"\n' "$id" "$NOW" "$result" "$quote"
    [ "$result" = worked ] || jq -r --arg fix "${fix:-$why}" '.id as $id
        | ((.open.records // []) + [.filled.record // empty] | unique | if length == 0 then ["(no record used)"] else . end)
        | "- \(join(", ")): \($fix) (\($id))"' <<<"$p" >> "$WORK/fix"
    $DRY || HOWDOI_CLOSED_BY=review HOWDOI_SECOND_READ="$SECOND_READ" bash "$PROMISES" close "$id" "$result" "$quote" | sed -n '2,$p'
done < <(bash "$PROMISES" state | jq -c --argjson n "$LIMIT" --argjson age "$MIN_AGE" '
    map(select((now - (.open.time | fromdateiso8601)) >= $age * 60)
        | select(.last.by != "review"))
    | sort_by(if .close | not then 0 elif .close.result != "worked" then 1 else 2 end)[:$n][]')

section() { [ ! -s "$2" ] || { printf '\n%s\n' "$1"; cat "$2"; }; }
section "To fix (/evolve-procedure):" "$WORK/fix"
section "Still missing (/update-records procedure, or how-do-i-fill.sh <id>):" "$WORK/write"
printf '\n%s reviewed%s.\n' "$COUNT" "$($DRY && echo ', dry run, nothing written')"
