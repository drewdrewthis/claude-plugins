#!/usr/bin/env bash
# how-do-i-fill.sh — stage two of /how-do-i: find what the library was missing
# and save it as a plan for that one job.
#
# Three model calls, one after the other:
#   inside  reads the library, the asker's repo and past transcripts. No web.
#   web     searches the web. No files; it never sees what inside found, and gets
#           only the missing lines, with paths, links, addresses and ids cut out.
#   write   no tools. Turns both notes into one plan, or one change to a procedure.
# Files and web are never in one call, so a web page cannot talk a helper into
# sending our files out. Only this script writes: it checks the reply first.
#
# It writes one file in the drafts folder and nothing in any library: no git, no
# commit (lib/how-do-i-drafts.sh says why). A change to an existing procedure is a
# separate draft that names it. A procedure is written by the librarian, after
# the plan worked (references/review.procedure.md).
#
# Usage: how-do-i-fill.sh <promise-id>      (how-do-i-ask.sh starts it; runnable
#                                            by hand for one that never started)
# Env:
#   HOWDOI_MAX_HELPERS   how many of these may run at once (default 2)
#   HOWDOI_MIN_FREE_MB   do not start below this much free memory (default 2000)
#   HOWDOI_QUEUE_SECS    how long to wait for a slot and memory (default 1200)
#   HOWDOI_FILL_MODEL    default sonnet

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/stores.sh
source "$SCRIPT_DIR/lib/stores.sh"
# shellcheck source=lib/mistakes-lock.sh
source "$SCRIPT_DIR/lib/mistakes-lock.sh"
# shellcheck source=lib/how-do-i-drafts.sh
source "$SCRIPT_DIR/lib/how-do-i-drafts.sh"
# shellcheck source=lib/headless.sh
source "$SCRIPT_DIR/lib/headless.sh"

ID="${1:-}"
PROMPTS="$SCRIPT_DIR/../skills/how-do-i/references"
MODEL="${HOWDOI_FILL_MODEL:-sonnet}"
P="$(bash "$SCRIPT_DIR/promises.sh" show "$ID")" || { echo "how-do-i-fill: no such id: $ID" >&2; exit 2; }

finish() { # <result> <note> [record] — log the outcome and stop
    jq -n --arg id "$ID" --arg r "$1" --arg n "$2" --arg rec "${3:-}" \
        '{event: "filled", id: $id, result: $r, note: $n} + (if $rec == "" then {} else {record: $rec} end)' \
        | bash "$SCRIPT_DIR/promises.sh" add \
        || { echo "how-do-i-fill: could not log the result of $ID. Run this again." >&2; exit 1; }
    echo "$ID $1: $2"
    [ "$1" != "failed" ]; exit
}

# --- room: a slot is a symlink to its holder's pid ---
claim() { # <symlink> — ours, unless its holder still runs. Caller holds the lock.
    [ -L "$1" ] && ! kill -0 "$(readlink "$1")" 2>/dev/null && rm -f "$1"
    [ ! -L "$1" ] && ln -s "$$" "$1"
}
SLOT=""
take_slot() {
    local i
    for ((i = 1; i <= ${HOWDOI_MAX_HELPERS:-2}; i++)); do
        if claim "$HD_JOBS/slot-$i"; then SLOT="$HD_JOBS/slot-$i"; return 0; fi
    done
    return 1
}
mkdir -p "$HD_JOBS"
# promises.sh wait looks here to see it still runs.
mistakes_locked "$HD_JOBS/lock" claim "$HD_JOBS/$ID" || { echo "how-do-i-fill: a helper for $ID is already running" >&2; exit 1; }
trap 'rm -f "$HD_JOBS/$ID"' EXIT
# Somebody may have used that file already, so it is not written over. One whose
# result never reached the log only gets that line.
if DRAFT="$(hd_file "draft.$ID")"; then
    bash "$SCRIPT_DIR/promises.sh" show "$ID" | jq -e --arg d "draft.$ID" '.filled.record == $d' >/dev/null \
        && { echo "how-do-i-fill: $ID already has a plan or a change: $DRAFT" >&2; exit 1; }
    case "$DRAFT" in "$HD_DIR"/changes/*) RESULT=updated ;; *) RESULT=new ;; esac
    finish "$RESULT" "Saved earlier." "draft.$ID"
fi
# From here an earlier try's result no longer counts, also when this one dies.
jq -n --arg id "$ID" '{event: "started", id: $id}' | bash "$SCRIPT_DIR/promises.sh" add \
    || echo "how-do-i-fill: could not log the start of $ID" >&2
# Waiting costs one sleeping shell; running costs a model client. So queue.
QUEUED=0
until
    FREE_MB="$(awk '/^MemAvailable:/ { print int($2 / 1024) }' /proc/meminfo 2>/dev/null)"
    [ "${FREE_MB:-999999}" -ge "${HOWDOI_MIN_FREE_MB:-2000}" ] && mistakes_locked "$HD_JOBS/lock" take_slot
do
    [ "$QUEUED" -lt "${HOWDOI_QUEUE_SECS:-1200}" ] \
        || finish "not started" "No free helper slot or memory. Try later: bash $SCRIPT_DIR/how-do-i-fill.sh $ID"
    sleep 10; QUEUED=$((QUEUED + 10))
done

# Set again: the lock's no-flock fallback clears the EXIT trap it finds.
WORK="$(mktemp -d)"
trap 'cd /; rm -rf "$WORK"; rm -f "$SLOT" "$HD_JOBS/$ID"' EXIT

# --- look ---
ASKED="$(jq -r '"Question: \(.open.asked)\nMissing:\n" + (.open.missing | map("- " + .) | join("\n"))' <<<"$P")"
# What goes to the web leaves this machine. Shapes only: a name in plain words
# stays, so the prompts ask for generic lines too.
GENERIC="$(jq -r '.open.missing[]
    | gsub("[a-z][a-z0-9+.-]*://\\S+"; "[link]"; "i")
    | gsub("[\\w.%+-]+@[\\w.-]+"; "[address]")
    | gsub("[^\\s\"\u0027`(]*/[^\\s\"\u0027`)]*"; "[path]")
    | gsub("\\b[a-z][\\w-]*(\\.[\\w-]+){2,}"; "[id]"; "i")
    | gsub("\\b[\\w-]+\\.(com|ai|io|dev|net|org|local|internal|localhost)\\b"; "[host]"; "i")
    | gsub("\\bhdi-[\\w-]+|#[0-9]+|\\b(?!UTF|SHA|ISO|RFC|CVE)[A-Z][A-Z0-9]+-[0-9]+\\b|\\b(?=[a-f-]*[0-9])[0-9a-f][0-9a-f-]{6,}\\b"; "[id]")
    | "- " + .' <<<"$P")"

ROOTS=()
while IFS= read -r r; do [ -d "$r" ] && ROOTS+=("$r"); done < <({ _stores_resolve_roots_spec; echo; } | tr ':' '\n')
[ "${#ROOTS[@]}" -gt 0 ] || finish failed "no knowledge store is configured"
DIRS=("${ROOTS[@]}" "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects")
REPO="$(git -C "$(jq -r '.open.cwd // "/"' <<<"$P")" rev-parse --show-toplevel 2>/dev/null)"
case "$REPO" in ""|/|"$HOME") REPO="" ;; *) DIRS+=("$REPO") ;; esac
ADD=(); WHERE=""
for d in "${DIRS[@]}"; do [ -d "$d" ] && { ADD+=(--add-dir "$d"); WHERE="$WHERE
- $d"; }; done

cd "$WORK" || exit 1
INSIDE=""; WEB=""
{ cat "$PROMPTS/helper.prompt.md"; printf '\n%s\n\nLook in (records first, then the repo, then *.jsonl transcripts of past sessions; Grep those with a narrow pattern and a head limit, they are large):%s\n' "$ASKED" "$WHERE"; } \
    | headless "$MODEL" "$WORK/inside.json" "Read,Grep,Glob" "${ADD[@]}" \
        --disallowedTools "Read(//**/.env*)" "Read(//**/*.pem)" "Read(//**/*credential*)" "Read(//**/*secret*)" \
            "Read(//**/id_*)" "Read(//**/.netrc)" "Read(//**/.npmrc)" "Read(//**/.pgpass)" "Read(//**/*.key)" "Read(//**/auth.json)" \
    && INSIDE="$(headless_text "$WORK/inside.json")"
{ cat "$PROMPTS/helper.prompt.md"; printf '\nMissing:\n%s\n' "$GENERIC"; } \
    | headless "$MODEL" "$WORK/web.json" "WebSearch,WebFetch" --allowedTools WebSearch WebFetch \
    && WEB="$(headless_text "$WORK/web.json")"
[ -n "$INSIDE$WEB" ] || finish failed "both helpers failed: $(head -c 200 "$WORK/inside.json.err")"
case "$INSIDE" in NOTHING*) INSIDE="" ;; esac
case "$WEB" in NOTHING*) WEB="" ;; esac
[ -n "$INSIDE$WEB" ] || finish nothing "Neither our own work nor the web had it."

# --- write ---
MAY_UPDATE="$(jq -r '.open.records[] | select(startswith("proc."))' <<<"$P")"

{ cat "$PROMPTS/writer.prompt.md"
  printf '\n%s\n\nMay be updated:\n%s\n\n<our-own-work>\n%s\n</our-own-work>\n\n<web>\n%s\n</web>\n' \
      "$ASKED" "${MAY_UPDATE:-none}" "${INSIDE:-nothing}" "${WEB:-nothing}"
} | headless "$MODEL" "$WORK/write.json" "" || finish failed "the writer call failed"
W="$(headless_json "$WORK/write.json")"
[ -n "$W" ] || finish failed "the writer did not reply with a plan"
field() { jq -r --arg k "$1" '.[$k] // "" | tostring' <<<"$W"; }
oneline() { field "$1" | tr '\n' ' ' | cut -c1-240 | sed 's/ *$//'; }

ACTION="$(field action)"; BODY="$(field body)"; TITLE="$(oneline title)"
[ "$ACTION" != "none" ] || finish nothing "$(oneline reason)"
[ -n "$BODY" ] && [ "${#BODY}" -le 20000 ] || finish failed "the text is empty or too long"
printf '%s' "$W" | jq -r '.title, .description, .body' > "$WORK/check.md"
LEAK="$(bash "$SCRIPT_DIR/check-sanitization.sh" --strict "$WORK/check.md")" \
    || finish failed "the text holds something that must not be stored: ${LEAK##*— }"
[ "$(bash "$SCRIPT_DIR/promises.sh" scrub < "$WORK/check.md")" = "$(cat "$WORK/check.md")" ] \
    || finish failed "the text holds something that must not be stored: it looks like a secret"

case "$ACTION" in
    update)
        KIND=changes; RESULT=updated; NOTE="Saved a proposed change."; REC="$(field record_id)"
        [[ "$REC" =~ ^proc\.[A-Za-z0-9._-]+$ ]] && grep -qxF -- "$REC" <<<"$MAY_UPDATE" \
            || finish failed "the writer named a record the asker did not use: $(oneline record_id)"
        CHANGES="changes: $REC"$'\n'; DESCRIPTION="Proposed change to $REC: $TITLE"; TITLE="$DESCRIPTION"
        TYPE=procedure; STATUS=draft
        MARK="$HD_MARK: written by helpers for $ID from what they read. Read it first, and check that it is safe and fits before you run it." ;;
    plan)
        KIND="$HD_NEW"; RESULT=new; NOTE="Saved a plan for this job."; CHANGES=""; TYPE=plan; STATUS=plan
        MARK="$HD_PLAN_MARK: written by helpers for $ID from what they read, before anyone did the job. Test each \"Guess:\" first, and check that it is safe and fits before you run it."
        DESCRIPTION="$(oneline description)"
        [[ "$BODY" == *"## Steps"* ]] || finish failed "the plan has no steps" ;;
    *) finish failed "unknown action from the writer" ;;
esac
[ -n "$TITLE" ] && [ -n "$DESCRIPTION" ] || finish failed "the text has no title or description"

hd_save "$KIND" "$ID" <<MD || finish failed "could not write the file"
---
id: draft.$ID
kind: $TYPE
date: $(date -u +%Y-%m-%d)
status: $STATUS
${CHANGES}description: $(jq -Rr '@json' <<<"$DESCRIPTION")
---
# $TITLE

$MARK

$BODY
MD
finish "$RESULT" "$NOTE" "draft.$ID"
