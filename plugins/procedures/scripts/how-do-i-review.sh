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
# open again.
#
# A helper's plan is confirmed by the job it was written for, or by a later
# question answered from it, and only when a tool call shows its steps being run:
# for its own job, after the plan came back. A failure from before that is not
# held against the plan either. A proposed change is confirmed by
# later questions only. Plans that worked are listed for the librarian to write
# up, confirmed changes as ready to apply; nothing is written to a library here.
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
# shellcheck source=lib/stores.sh
source "$SCRIPT_DIR/lib/stores.sh"
# shellcheck source=lib/how-do-i-drafts.sh
source "$SCRIPT_DIR/lib/how-do-i-drafts.sh"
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
        -h|--help) sed -n '2,26p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "how-do-i-review: unknown flag: $1" >&2; exit 2 ;;
    esac
done

WORK="$(mktemp -d)"; trap 'cd /; rm -rf "$WORK"' EXIT
cd "$WORK" || exit 1
: > "$WORK/fix"; : > "$WORK/write"; : > "$WORK/confirmed"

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
    tail -n "+$from" "$best" | jq -Rr 'fromjson? | .message? | objects | .role as $role | .content
        | if type == "string" then [{type: "text", text: .}] else . end | .[]? | objects
        | def cut: gsub("\n"; "\n  ") | .[:1500];
          if .type == "text" then "\($role | ascii_upcase): \(.text | cut)"
          elif .type == "tool_use" then "TOOL CALL: \(.input | .command? // . | tostring | cut)"
          elif .type == "tool_result" then
              (.content | if type == "array" then map(.text? // "") | join("\n") else tostring end)
              # What the library said is not evidence that it works.
              | (if test("You now owe one line|Second answer for hdi-|> Not checked yet|> Plan, not a procedure") then "LIBRARY ANSWER: " else "TOOL RESULT: " end) + cut
          else empty end' > "$WORK/full"
    # Not a pipe into head: jq would die of SIGPIPE on every long session.
    head -c 60000 "$WORK/full" | bash "$PROMISES" scrub
}

squash() { tr -s '[:space:]' ' '; }

# seen <label, or "" for any> <quote> [<file>] — is the quote really in a message
# with that label? Every message starts with one, and its other lines are indented. Under
# 12 characters ("ok", "exit 0") a quote proves nothing.
seen() {
    [ "${#2}" -ge 12 ] && awk -v t="$1" '/^[A-Z][A-Z ]*: / { on = (t == "" || index($0, t ": ") == 1) } on' "${3:-$WORK/text}" \
        | squash | grep -F -- "$2" >/dev/null
}

FAILED=0
save() { # <event> — false when it was not written: the promise changed since we read it, or the log failed
    $DRY && return
    bash "$PROMISES" add "$(jq -c .last <<<"$p")" <<<"$1"
    case $? in
        0) return ;;
        3) printf '%s  skipped: it changed during the review\n' "$id" ;;
        *) printf '%s  NOT SAVED: could not write the log\n' "$id"; FAILED=1 ;;
    esac
    return 1
}

record() { # <id> <result> <why> — a verdict that closes nothing
    local to="stays $NOW"
    [ "$NOW" != worked ] || to="said worked, no proof, open again"
    save "$(jq -n --arg id "$1" --arg r "$2" --arg w "$3" \
        '{event: "checked", id: $id, result: $r, why: $w, by: "review"}')" && printf '%s  %s: %s\n' "$1" "$to" "$3"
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
    DRAFTS="$(jq -r '.open.records[]? | select(test("^draft\\.hdi-[0-9a-f-]+$"))' <<<"$p")"
    # The plan written for this very job counts from where the agent got it.
    awk -v m="Second answer for $id: " 'index($0, m) { on = 1 } on' "$WORK/text" > "$WORK/after"
    [ ! -s "$WORK/after" ] || [ ! -f "$HD_DIR/$HD_NEW/$id.md" ] || DRAFTS="${DRAFTS:+$DRAFTS
}draft.$id"
    if ! { cat "$PROMPT"; jq -r '"\nQuestion: \(.open.asked)\nRecords used: \(.open.records | join(", "))\nThe agent said: \(.close // {} | "\(.result // "nothing") \(.proof // "")")\n"' <<<"$p"
           for d in $DRAFTS; do printf '<draft id="%s">\n' "$d"; hd_print "$d"; echo "</draft>"; done
           echo "<transcript>"; cat "$WORK/text"; echo "</transcript>"; } \
        | headless "${HOWDOI_REVIEW_MODEL:-sonnet}" "$WORK/reply.json" ""; then
        printf '%s  skipped: the model call failed\n' "$id"; continue
    fi
    v="$(headless_json "$WORK/reply.json")"
    result="$(jq -r '.result // ""' <<<"$v")"; quote="$(jq -r '.quote // ""' <<<"$v" | squash | sed 's/^ //; s/ $//')"
    why="$(jq -r '.why // ""' <<<"$v")"; fix="$(jq -r '.fix // ""' <<<"$v" | squash)"
    case "$result" in
        worked|changed) label="TOOL RESULT" ;;
        "did not work") label="" ;;
        *) record "$id" unclear "${why:-no usable verdict}"; continue ;;
    esac
    if ! seen "$label" "$quote"; then
        record "$id" unclear "said \"$result\", but its quote is too short or not in a tool result"; continue
    fi
    # The job's own plan answers only for what a tool showed after it came. The
    # agent's words there may be about an earlier failure.
    seen "TOOL RESULT" "$quote" "$WORK/after" || DRAFTS="$(grep -vxF -- "draft.$id" <<<"$DRAFTS")"
    CONFIRMED="[]"
    for d in $DRAFTS; do
        # A plan whose steps were changed on the way still got the job done.
        case "$result:$(hd_file "$d")" in worked:*|changed:"$HD_DIR/$HD_NEW"/*) ;; *) continue ;; esac
        from_file="$WORK/text"
        [ "$d" != "draft.$id" ] || from_file="$WORK/after"
        ran="$(jq -r --arg d "$d" '[.used[]? | objects | select(.id == $d).ran // "" | strings][0] // ""' <<<"$v" | squash | sed 's/^ //; s/ $//')"
        [ -n "$ran" ] || continue
        # A short command counts when it is the whole call.
        seen "TOOL CALL" "$ran" "$from_file" || grep -qxF -- "TOOL CALL: $ran" "$from_file" || continue
        CONFIRMED="$(jq -c --arg d "$d" '. + [$d]' <<<"$CONFIRMED")"
    done
    save "$(jq -n --arg id "$id" --arg r "$result" --arg p "$quote" --arg w "${fix:-$why}" --arg t "$DRAFTS" --argjson c "$CONFIRMED" \
        '{event: "close", id: $id, result: $r, proof: $p, by: "review", confirmed: $c, tried: ($t | split("\n"))}
         + (if $r == "worked" or $w == "" then {} else {why: $w} end)')" || continue
    jq -r --argjson c "$CONFIRMED" --arg r "$result" '. as $p | $c[] | [., $p.id, $r, ($p.open.session // "unknown")] | @tsv' <<<"$p" >> "$WORK/confirmed"
    printf '%s  %s -> %s: "%s"\n' "$id" "$NOW" "$result" "$quote"
    # A plan that got there with changes is written up, not fixed.
    [ "$result" = worked ] || jq -r --arg fix "${fix:-$why}" --arg drafts "$DRAFTS" --argjson c "$CONFIRMED" '.id as $id
        | ((.open.records // []) + ($drafts | split("\n")) | unique - $c
            | if length > 0 then . elif $c == [] then ["(no record used)"] else empty end)
        | "- \(join(", ")): \($fix) (\($id))"' <<<"$p" >> "$WORK/fix"
done < <(bash "$PROMISES" state | jq -c --argjson n "$LIMIT" --argjson age "$MIN_AGE" '
    map(select((now - (.open.time | fromdateiso8601)) >= $age * 60)
        | select(.last.by != "review"))
    | sort_by(if .close | not then 0 elif .close.result != "worked" then 1 else 2 end)[:$n][]')

# Also those confirmed on earlier nights, as long as their file is still there.
bash "$PROMISES" state | jq -r '.[] | select(.close.by == "review") | . as $p | .close.confirmed[]? | [., $p.id, $p.close.result, ($p.open.session // "unknown")] | @tsv' >> "$WORK/confirmed"
: > "$WORK/plans"; : > "$WORK/changes"
sort -u "$WORK/confirmed" | while IFS=$'\t' read -r d id how session; do
    f="$(hd_file "$d")" || continue
    case "$f" in "$HD_DIR/$HD_NEW"/*) to="$WORK/plans" ;; *) to="$WORK/changes" ;; esac
    printf -- '- %s (%s: %s in %s, session %s)\n' "$f" "$(sed -n 's/^# //p' "$f" | head -n 1)" "$how" "$id" "$session" >> "$to"
done

section() { [ ! -s "$2" ] || { printf '\n%s\n' "$1"; cat "$2"; }; }
section "For the librarian to write up (/update-records procedure, from what was really done in that session; then delete the plan):" "$WORK/plans"
section "Proposed changes that worked (/evolve-procedure; then delete the draft):" "$WORK/changes"
section "To fix (/evolve-procedure):" "$WORK/fix"
section "Still missing (how-do-i-fill.sh <id> for a plan; a procedure only after the work was done):" "$WORK/write"
printf '\n%s reviewed%s.\n' "$COUNT" "$($DRY && echo ', dry run, nothing written')"
exit "$FAILED"
