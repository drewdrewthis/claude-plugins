#!/usr/bin/env bash
# promises.sh — the append-only log behind /how-do-i, and the only thing that
# reads or writes it. Every question asked is an open promise: the asker owes
# one close, saying whether the answer worked. No model, no network.
#
# Usage:
#   promises.sh list                          open ones, oldest first, with age
#   promises.sh close <id> <result>           result: worked | did-not-work | changed;
#                                             the proof on stdin, or as a third argument
#   promises.sh summary                       per procedure: how often it worked
#   promises.sh wait <id>                     block until stage two is back, print it
#
# Internal (the other how-do-i-*.sh scripts):
#   promises.sh open <question> <records-json> <missing-json>   prints the new id
#   promises.sh add [<last>]                  one event object on stdin; with <last>, only
#                                             while that is still the promise's last (else 3)
#   promises.sh last-result <draft-id>        how that plan last went, as JSON; nothing if untried
#   promises.sh show <id>                     {id, open, close, filled, checked, last}
#   promises.sh scrub                         stdin with secrets removed
#
# LOG: one JSON object per line, never edited. Events:
#   open     id, time, session, agent, cwd, asked, records, missing
#   started  id, time                                 (a helper began; an earlier
#            filled no longer counts)
#   filled   id, time, result, record, note           (stage two came back)
#   delivered id, time, record                       (`wait` gave the asker that plan)
#   close    id, time, result, proof, by              (by: asker | review; the
#            review adds confirmed: the plans and changes it saw used,
#            tried: those the asker had by then, and why: what was different or failed)
#   checked  id, time, result, why, by                (review could not tell)
# Each also has a random `rev`, so two alike in the same second still differ.
# The latest close of an id is the one that counts. A "worked" the review finds
# no proof for counts as open again.
#
# Safe with many writers: every append holds one lock (lib/mistakes-lock.sh).
# A broken line is skipped by readers, and never glued to the next one.
#
# Env:
#   HOWDOI_LOG   the file. Default: $(procedures_state_dir)/how-do-i.jsonl

set -uo pipefail
umask 077

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/stores.sh
source "$SCRIPT_DIR/lib/stores.sh"
# shellcheck source=lib/mistakes-lock.sh
source "$SCRIPT_DIR/lib/mistakes-lock.sh"
# shellcheck source=lib/how-do-i-drafts.sh
source "$SCRIPT_DIR/lib/how-do-i-drafts.sh"

LOG="${HOWDOI_LOG:-$(procedures_state_dir)/how-do-i.jsonl}"
MAX_CHARS=500

die() { printf 'promises: %s\n' "$1" >&2; exit "${2:-1}"; }
usage() { sed -n '/^# Usage:/,/^# LOG:/p' "${BASH_SOURCE[0]}" | sed -e 's/^# \{0,1\}//' -e '$d'; }
random_hex() { od -An -N4 -tx1 /dev/urandom | tr -d ' \n'; }
now() { date -u +%Y-%m-%dT%H:%M:%SZ; }

command -v jq >/dev/null 2>&1 || die "jq not found"

# Questions and proofs are free text, so obvious secrets are cut out on the way
# in. Shapes only: this is a floor, not a full secret scanner.
# shellcheck disable=SC2016
SCRUB='def scrub:
    gsub("-----BEGIN [A-Z ]*PRIVATE KEY-----[\\s\\S]*"; "[removed]")
  | gsub("\\b(sk-|sk_(live|test)_|gh[pousr]_|github_pat_|xox[a-z]-|glpat-|ops_|AKIA|AIza)[A-Za-z0-9_-]{12,}"; "[removed]")
  | gsub("\\beyJ[A-Za-z0-9_-]{8,}(\\.[A-Za-z0-9_-]+)*"; "[removed]")
  | gsub("(?<k>\\bbearer\\s+)[A-Za-z0-9._~+/=-]{12,}"; .k + "[removed]"; "i")
  | gsub("(?<k>authorization:\\s*basic\\s+)[A-Za-z0-9+/=]{8,}"; .k + "[removed]"; "i")
  | gsub("(?<k>--pass(word)?[ =])[^\\s$<{]\\S*"; .k + "[removed]"; "i")
  | gsub("(?<k>://[^/\\s:@]+:)[^@\\s/]+@"; .k + "[removed]@")
  | gsub("(?<k>(key|token|secret|passw(or)?d)[\"\u0027]?\\s*[=:]\\s*[\"\u0027]?)[^\\s\"\u0027$<{][^\\s\"\u0027]{5,}"; .k + "[removed]"; "i");'

# --- write ---

_append_line() { # <line> [<last>] — caller holds the lock
    [ -z "${2:-}" ] || [ "$(cmd_show "$(jq -r .id <<<"$1")" | jq -c .last)" = "$2" ] || return 3
    [ ! -s "$LOG" ] || [ -z "$(tail -c 1 "$LOG")" ] || printf '\n' >> "$LOG" || return 1
    printf '%s\n' "$1" >> "$LOG" && chmod 600 "$LOG"
}

add_event() { # [<last>], event object on stdin
    local line
    line="$(jq -c --arg time "$(now)" --arg rev "$(random_hex)" --argjson max "$MAX_CHARS" "$SCRUB"'
        def short: if length > $max then .[:$max] + "..." else . end;
        {event, id, time: $time, rev: $rev} + .
        | walk(if type == "string" then scrub | short else . end)')" || return 1
    [ -n "$line" ] || return 1
    mkdir -p "$(dirname "$LOG")" || return 1
    mistakes_locked "$LOG.lock" _append_line "$line" "${1:-}"
}

cmd_open() { # <question> <records-json> <missing-json>
    local id
    id="hdi-$(date -u +%Y%m%d)-$(random_hex)"
    jq -n --arg id "$id" --arg s "${CLAUDE_CODE_SESSION_ID:-unknown}" --arg a "${CLAUDE_CODE_AGENT:-}" \
        --arg cwd "$PWD" --arg q "$1" --argjson r "$2" --argjson m "$3" \
        '{event: "open", id: $id, session: $s} + (if $a == "" then {} else {agent: $a} end)
         + {cwd: $cwd, asked: $q, records: $r, missing: $m}' | add_event || return 1
    printf '%s\n' "$id"
}

# --- read ---

# All promises as one array of {id, open, close, filled, checked}, last event of
# each kind winning; `last` is the last one an agent or the review wrote, and
# `had` the plan `wait` had given the asker before the close. `nth` is the
# close's place in the log: two events can share a second. Broken lines are dropped.
state() {
    [ -f "$LOG" ] || { echo '[]'; return; }
    jq -Rn '[inputs | fromjson? | objects | select((.id | type) == "string" and (.event | type) == "string")]
        | reduce to_entries[] as {key: $n, value: $e} ({}; .[$e.id] += {id: $e.id, ($e.event): $e}
            | if $e.event == "started" then del(.[$e.id].filled) elif $e.event == "filled" or $e.event == "delivered" then . else .[$e.id].last = $e end
            | if $e.event == "close" then .[$e.id] += {had: .[$e.id].delivered.record, nth: $n} else . end
            | if $e.event == "checked" and .[$e.id].close.result == "worked" then del(.[$e.id].close) else . end)
        | [.[] | select(.open)] | sort_by(.open.time)' "$LOG"
}

cmd_show() { state | jq -ce --arg id "$1" '.[] | select(.id == $id)'; }

# How a plan last went, as {result, by, text, id}; nothing when nobody tried it.
# A result counts only when the plan had reached that asker before it: its own
# through `wait`, or an earlier one its answer used. The review checks that in
# the transcript, and "worked" only when it saw the plan used. The text is
# somebody else's and goes to another agent, so it comes out as one short line
# without control or invisible characters, or double quotes to break out of.
cmd_last_result() { # <draft-id>
    state | jq -c --arg d "$1" '
        def has($l): ($l // []) | index($d) != null;
        def quotable: gsub("\u001b\\[[0-9;?]*[ -/]*[@-~]"; "") | gsub("[\\s\\p{Cc}]+"; " ") | gsub("\\p{Cf}"; "")
            | gsub("\""; "\u0027") | gsub("^ +| +$"; "") | if length > 200 then .[:200] + "..." else . end;
        map(select(.close) | select(
            if .close.by != "review" then has(.open.records) or .had == $d
            elif .close.result == "did not work" then has(.close.tried // .open.records)
            else has(.close.confirmed) end))
        | sort_by(.nth) | last // empty
        | {result: .close.result, by: .close.by, text: (.close.why // .close.proof // "" | quotable), id}'
}

cmd_list() {
    state | jq -r '
        def age: (now - fromdateiso8601) as $s
            | if $s >= 86400 then "\($s / 86400 | floor)d" elif $s >= 3600 then "\($s / 3600 | floor)h"
              else "\($s / 60 | floor)m" end;
        map(select(.close | not))
        | if length == 0 then "Nothing open." else
            (.[] | "\(.id)  \(.open.time | try age catch "?")  \(.open.agent // .open.session // "?" | .[:20])  \(.open.asked | gsub("\\s+"; " ") | .[:100])"),
            "\(length) open." end'
}

cmd_summary() {
    printf '%6s %6s %8s %6s  %s\n' worked failed changed open procedure
    state | jq -r '
        [.[] | (.close.result // "open") as $r
             | ((.open.records // []) | unique[] | select(test("^(proc|draft)\\."))) as $rec | {rec: $rec, r: $r}]
        | group_by(.rec)
        | map({rec: .[0].rec, w: map(select(.r == "worked")) | length, f: map(select(.r == "did not work")) | length,
               c: map(select(.r == "changed")) | length, o: map(select(.r == "open")) | length})
        | sort_by(-.f, -.c, -.w)[] | [.w, .f, .c, .o, .rec] | @tsv' \
        | while IFS=$'\t' read -r w f c o rec; do printf '%6s %6s %8s %6s  %s\n' "$w" "$f" "$c" "$o" "$rec"; done
}

cmd_close() { # <id> <result> [<proof>], else the proof on stdin
    local id="${1:-}" result="${2:-}" proof
    case "$result" in
        worked|changed) ;;
        did-not-work|"did not work") result="did not work" ;;
        *) die "result must be worked, did-not-work or changed" 2 ;;
    esac
    if [ "$#" -ge 3 ]; then proof="$3"; else proof="$(hd_stdin)"; fi
    [ -n "$(printf '%s' "$proof" | tr -d '[:space:]')" ] \
        || die "say what proves it, or what was different, on stdin or as the third argument" 2
    cmd_show "$id" >/dev/null || die "no such id: $id (see: promises.sh list)"
    jq -n --arg id "$id" --arg r "$result" --arg p "$proof" \
        '{event: "close", id: $id, result: $r, proof: $p, by: "asker"}' | add_event \
        || die "could not write $LOG"
    printf 'Closed %s: %s\n' "$id" "$result"
}

cmd_wait() { # <id>
    local id="$1" p f alive waited=0 step="${HOWDOI_WAIT_POLL_SECS:-10}"
    while :; do
        # Asked before the log is read: a helper logs its result, then ends.
        alive=true; kill -0 "$(readlink "$HD_JOBS/$id" 2>/dev/null)" 2>/dev/null || alive=false
        p="$(cmd_show "$id")" || die "no such id: $id"
        f="$(jq -c '.filled // empty' <<<"$p")"
        # While a helper runs, a result in the log is from an earlier try.
        [ -z "$f" ] || $alive || break
        # A helper needs a moment to start; after that, not running means stopped.
        $alive || [ "$waited" -lt "${HOWDOI_START_SECS:-30}" ] \
            || die "the helper for $id stopped without a result. Start it again: bash $SCRIPT_DIR/how-do-i-fill.sh $id"
        [ "$waited" -lt "${HOWDOI_WAIT_SECS:-3000}" ] || die "stage two of $id is not back after ${waited}s"
        sleep "$step"; waited=$((waited + step))
    done
    local result rec
    result="$(jq -r .result <<<"$f")"; rec="$(jq -r '.record // empty' <<<"$f")"
    case "$result" in
        new)
            jq -n --arg id "$id" --arg rec "$rec" '{event: "delivered", id: $id, record: $rec}' | add_event \
                || echo "promises: could not log that you have this plan" >&2
            printf 'Second answer for %s: a PLAN for this one job, not a procedure (%s). Nobody has done it yet.\n' "$id" "$rec"
            printf 'Follow it: test each "Guess:" first, check that it is safe before you run it, and change it when reality differs.\n'
            printf 'Do not write the procedure yourself: the librarian does that, after it worked. When it worked, close the question with the proof (use "changed" and say what differed, if you had to change the plan):\n'
            printf "bash \"%s\" close %s worked <<'END_OF_PROOF'\n<what proves it>\nEND_OF_PROOF\n\n" "$SCRIPT_DIR/promises.sh" "$id"
            hd_print "$rec" ;;
        updated)
            printf 'Second answer for %s: %s, NOT CHECKED YET. Read it first, and check that it is safe and fits before you run it.\n\n' "$id" "$rec"
            hd_print "$rec" ;;
        nothing) printf 'Second answer for %s: the helpers found nothing. %s\n' "$id" "$(jq -r '.note // ""' <<<"$f")" ;;
        *) printf 'Second answer for %s: %s. %s\n' "$id" "$result" "$(jq -r '.note // ""' <<<"$f")" ;;
    esac
}

cmd_scrub() { jq -Rrs "$SCRUB"' scrub'; }

cmd="${1:-}"; [ "$#" -eq 0 ] || shift
case "$cmd" in
    list)    cmd_list ;;
    summary) cmd_summary ;;
    close)   cmd_close "$@" ;;
    wait)    [ "$#" -eq 1 ] || die "wait needs one id" 2; cmd_wait "$1" ;;
    last-result) [ "$#" -eq 1 ] || die "last-result needs one id" 2; cmd_last_result "$1" ;;
    show)    [ "$#" -eq 1 ] || die "show needs one id" 2; cmd_show "$1" ;;
    open)    [ "$#" -eq 3 ] || die "open needs question, records, missing" 2; cmd_open "$@" ;;
    add)     add_event "$@" ;;
    state)   state ;;
    scrub)   cmd_scrub ;;
    -h|--help) usage ;;
    *) usage >&2; exit 2 ;;
esac
