#!/usr/bin/env bash
# how-do-i-fill.sh — stage two of /how-do-i: find what the library was missing
# and save it as a procedure marked "not checked yet".
#
# Three model calls, one after the other:
#   inside  reads the library, the asker's repo and past transcripts. No web.
#   web     searches the web. No files, and it never sees what inside found.
#   write   no tools. Turns both notes into one procedure.
# Files and web are never in one call, so a web page cannot talk a helper into
# sending our files out. Only this script writes: it checks the reply first.
#
# New work follows /update-records procedure (draft + EVOLUTION.md). A change to
# an existing procedure is ADDED as a proposed change; its steps are never
# rewritten by something nobody has tried.
#
# Usage: how-do-i-fill.sh <promise-id>      (how-do-i-ask.sh starts it; runnable
#                                            by hand for one that never started)
# Env:
#   HOWDOI_MAX_HELPERS   how many of these may run at once (default 2)
#   HOWDOI_MIN_FREE_MB   do not start below this much free memory (default 2000)
#   HOWDOI_QUEUE_SECS    how long to wait for a slot and memory (default 1200)
#   HOWDOI_FILL_MODEL    default sonnet
#   HOWDOI_SAVE_ROOT     store for new procedures. Default: $CODEX_ROOT, else the
#                        store that already holds the most procedures.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/stores.sh
source "$SCRIPT_DIR/lib/stores.sh"
# shellcheck source=lib/mistakes-lock.sh
source "$SCRIPT_DIR/lib/mistakes-lock.sh"
# shellcheck source=lib/how-do-i-records.sh
source "$SCRIPT_DIR/lib/how-do-i-records.sh"
# shellcheck source=lib/headless.sh
source "$SCRIPT_DIR/lib/headless.sh"

ID="${1:-}"
PROMPTS="$SCRIPT_DIR/../skills/how-do-i/references"
MODEL="${HOWDOI_FILL_MODEL:-sonnet}"
P="$(bash "$SCRIPT_DIR/promises.sh" show "$ID")" || { echo "how-do-i-fill: no such id: $ID" >&2; exit 2; }

finish() { # <result> <note> [record] — log the outcome and stop
    jq -n --arg id "$ID" --arg r "$1" --arg n "$2" --arg rec "${3:-}" \
        '{event: "filled", id: $id, result: $r, note: $n} + (if $rec == "" then {} else {record: $rec} end)' \
        | bash "$SCRIPT_DIR/promises.sh" add
    echo "$ID $1: $2"
    [ "$1" != "failed" ]; exit
}

# --- room: a slot is a symlink to its holder's pid ---
SLOTS="$(procedures_state_dir)/how-do-i-helpers"
SLOT=""
take_slot() {
    local i s
    for ((i = 1; i <= ${HOWDOI_MAX_HELPERS:-2}; i++)); do
        s="$SLOTS/slot-$i"
        [ -L "$s" ] && ! kill -0 "$(readlink "$s")" 2>/dev/null && rm -f "$s"
        if [ ! -L "$s" ] && ln -s "$$" "$s"; then SLOT="$s"; return 0; fi
    done
    return 1
}
mkdir -p "$SLOTS"
# Waiting costs one sleeping shell; running costs a model client. So queue.
QUEUED=0
until
    FREE_MB="$(awk '/^MemAvailable:/ { print int($2 / 1024) }' /proc/meminfo 2>/dev/null)"
    [ "${FREE_MB:-999999}" -ge "${HOWDOI_MIN_FREE_MB:-2000}" ] && mistakes_locked "$SLOTS/lock" take_slot
do
    [ "$QUEUED" -lt "${HOWDOI_QUEUE_SECS:-1200}" ] \
        || finish "not started" "No free helper slot or memory. Try later: bash $SCRIPT_DIR/how-do-i-fill.sh $ID"
    sleep 10; QUEUED=$((QUEUED + 10))
done

# Set only now: the lock's no-flock fallback clears the EXIT trap it finds.
WORK="$(mktemp -d)"
trap 'cd /; rm -rf "$WORK"; rm -f "$SLOT"' EXIT

# --- look ---
ASKED="$(jq -r '"Question: \(.open.asked)\nMissing:\n" + (.open.missing | map("- " + .) | join("\n"))' <<<"$P")"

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
    | headless "$MODEL" "$WORK/inside.json" --tools "Read,Grep,Glob" "${ADD[@]}" \
        --disallowedTools "Read(//**/.env*)" "Read(//**/*.pem)" "Read(//**/*credential*)" "Read(//**/*secret*)" \
            "Read(//**/id_*)" "Read(//**/.netrc)" "Read(//**/.npmrc)" "Read(//**/.pgpass)" \
    && INSIDE="$(headless_text "$WORK/inside.json")"
{ cat "$PROMPTS/helper.prompt.md"; printf '\n%s\n' "$ASKED"; } \
    | headless "$MODEL" "$WORK/web.json" --tools "WebSearch,WebFetch" --allowedTools WebSearch WebFetch \
    && WEB="$(headless_text "$WORK/web.json")"
[ -n "$INSIDE$WEB" ] || finish failed "both helpers failed: $(head -c 200 "$WORK/inside.json.err")"
case "$INSIDE" in NOTHING*) INSIDE="" ;; esac
case "$WEB" in NOTHING*) WEB="" ;; esac
[ -n "$INSIDE$WEB" ] || finish nothing "Neither our own work nor the web had it."

# --- write ---
SAVE_ROOT="${HOWDOI_SAVE_ROOT:-${CODEX_ROOT:-}}"
if [ -z "$SAVE_ROOT" ]; then
    most=-1
    for r in "${ROOTS[@]}"; do
        n="$(find "$r" -name PROCEDURE.md 2>/dev/null | wc -l)"
        [ "$n" -gt "$most" ] && { most="$n"; SAVE_ROOT="$r"; }
    done
fi
RECDIR="$(stores_records_dir "$SAVE_ROOT")"
case "$RECDIR" in /*) ;; *) RECDIR="$SAVE_ROOT/$RECDIR" ;; esac
MAY_UPDATE="$(jq -r '.open.records[] | select(startswith("proc."))' <<<"$P")"

{ cat "$PROMPTS/writer.prompt.md"
  printf '\n%s\n\nMay be updated:\n%s\n\nAreas: %s\n\n<our-own-work>\n%s\n</our-own-work>\n\n<web>\n%s\n</web>\n' \
      "$ASKED" "${MAY_UPDATE:-none}" "$(ls "$RECDIR/procedures" 2>/dev/null | tr '\n' ' ')" "${INSIDE:-nothing}" "${WEB:-nothing}"
} | headless "$MODEL" "$WORK/write.json" --tools "" || finish failed "the writer call failed"
W="$(headless_json "$WORK/write.json")"
[ -n "$W" ] || finish failed "the writer did not reply with a procedure"
field() { jq -r --arg k "$1" '.[$k] // "" | tostring' <<<"$W"; }
oneline() { field "$1" | tr '\n' ' ' | cut -c1-240 | sed 's/ *$//'; }

ACTION="$(field action)"; BODY="$(field body)"; TITLE="$(oneline title)"
[ "$ACTION" != "none" ] || finish nothing "$(oneline reason)"
[ -n "$BODY" ] && [ "${#BODY}" -le 20000 ] || finish failed "the procedure text is empty or too long"
printf '%s' "$W" | jq -r '.title, .description, .body' > "$WORK/check.md"
LEAK="$(bash "$SCRIPT_DIR/check-sanitization.sh" --strict "$WORK/check.md")" \
    || finish failed "the text holds something that must not be stored: ${LEAK##*— }"
[ "$(bash "$SCRIPT_DIR/promises.sh" scrub < "$WORK/check.md")" = "$(cat "$WORK/check.md")" ] \
    || finish failed "the text holds something that must not be stored: it looks like a secret"
MARK="$HR_MARK: written by helpers for $ID from what they read. Nobody has followed it. The first use that worked, once the review has seen the proof, removes this line."

save_change() { # <root> <PROCEDURE.md> <record-id>
    local e="${2%/*}/EVOLUTION.md"
    hr_keep "$WORK" "$2" "$e"
    printf '\n## Proposed change (%s): %s\n\n%s\n\n%s\n' "$ID" "${TITLE:-change}" "$MARK" "$BODY" >> "$2" || finish failed "could not write $2"
    hr_log_evolution "$2" "proposed, not checked yet, for $ID: $TITLE"
    ERR="$(hr_save "$1" "$WORK" "1 procedure change proposed" "a question found it wanting" "$ID" "$2" "$e")" \
        || finish failed "Not saved: $ERR"
    finish updated "Saved and committed. $ERR" "$3"
}

if [ "$ACTION" = "update" ]; then
    REC="$(field record_id)"
    [[ "$REC" =~ ^proc\.[A-Za-z0-9._-]+$ ]] && grep -qxF -- "$REC" <<<"$MAY_UPDATE" \
        || finish failed "the writer named a record the asker did not use: $(oneline record_id)"
    HIT="$(hr_find "$REC")" || finish failed "record not found: $REC"
    save_change "${HIT%%$'\t'*}" "${HIT#*$'\t'}" "$REC"
fi

[ "$ACTION" = "new" ] || finish failed "unknown action from the writer"
AREA="$(field area)"; NAME="$(field name)"
for s in "$AREA" "$NAME"; do
    [[ "$s" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] && [ "${#s}" -le 80 ] || finish failed "bad area or name from the writer"
done
[[ "$BODY" == *"## Steps"* ]] || finish failed "the procedure has no steps"
[ -n "$TITLE" ] && [ -n "$(oneline description)" ] || finish failed "the procedure has no title or description"
DIR="$RECDIR/procedures/$AREA/$NAME"; REC="proc.$AREA.$NAME"
if [ -e "$DIR/PROCEDURE.md" ]; then
    grep -qxF -- "$REC" <<<"$MAY_UPDATE" || finish failed "$REC exists already, and the asker did not use it"
    save_change "$SAVE_ROOT" "$DIR/PROCEDURE.md" "$REC"
fi
HIT="$(hr_find "$REC")" && finish failed "the id $REC is already taken elsewhere"
TODAY="$(date -u +%Y-%m-%d)"
KEYWORDS="$(jq -c '[.keywords[]? | tostring | ascii_downcase | gsub("[^a-z0-9 ._-]"; "") | select(. != "")][:8]
    | if length == 0 then ["how-do-i"] else . end' <<<"$W")"
hr_keep "$WORK" "$DIR/PROCEDURE.md" "$DIR/EVOLUTION.md"
mkdir -p "$DIR" || finish failed "could not create $DIR"
cat > "$DIR/PROCEDURE.md" <<MD
---
id: $REC
kind: procedure
date: $TODAY
keywords: $KEYWORDS
links: {}
status: draft
description: $(oneline description | jq -Rr '@json')
---
# $TITLE

$MARK

$BODY
MD
cat > "$DIR/EVOLUTION.md" <<MD
---
id: $REC.evolution
kind: procedure
date: $TODAY
keywords: $KEYWORDS
links: {}
status: active
---

# Evolution — $NAME

- $TODAY — origin: drafted by /how-do-i helpers for $ID; not checked yet.
MD
ERR="$(hr_save "$SAVE_ROOT" "$WORK" "1 procedure drafted" "a question found nothing" "$ID" "$DIR/PROCEDURE.md" "$DIR/EVOLUTION.md")" \
    || finish failed "Not saved: $ERR"
finish new "Saved and committed. $ERR" "$REC"
