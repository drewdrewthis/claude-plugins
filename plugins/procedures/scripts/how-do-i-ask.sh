#!/usr/bin/env bash
# how-do-i-ask.sh — what /how-do-i runs: one plain question in, the library's
# answer out, the question logged as an open promise, and stage two started when
# something is missing.
#
# Stage one is how-do-i.sh with the librarian's answer prompt
# (skills/how-do-i/references/answer.prompt.md). Stage two is how-do-i-fill.sh,
# started detached from here rather than by the asker, because many agent types
# have no Agent tool and a subagent's own children end with it. The asker hears
# back by running `promises.sh wait <id>` in the background.
#
# Facts and past decisions ("why did we decide X") are answered the same way, but
# start no helpers: those write procedures, and our own history is not on the web.
#
# Usage: how-do-i-ask.sh "<question>"
# Exit: 0 answered (also when nothing was found), 1 lookup failed, 2 usage.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROMISES="$SCRIPT_DIR/promises.sh"
# shellcheck source=lib/stores.sh
source "$SCRIPT_DIR/lib/stores.sh"
# shellcheck source=lib/how-do-i-drafts.sh
source "$SCRIPT_DIR/lib/how-do-i-drafts.sh"

[ -z "${HOWDOI_HELPER:-}" ] || { echo "how-do-i: a helper may not ask the library again" >&2; exit 1; }
case "${1:-}" in -h|--help) sed -n '2,16p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;; esac
[ "$#" -eq 1 ] && [ -n "$(printf '%s' "$1" | tr -d '[:space:]')" ] \
    || { echo 'Usage: how-do-i-ask.sh "<question>"' >&2; exit 2; }

QUESTION="$(printf '%s' "$1" | bash "$PROMISES" scrub)" || exit 1

log_open() { # <records-json> <missing-json>
    ID="$(bash "$PROMISES" open "$QUESTION" "$1" "$2")" && [ -n "$ID" ] \
        || { ID=""; echo "how-do-i: WARNING: could not log this question" >&2; }
}

# Does it ask for a fact or a past decision? Anything unclear counts as a how-to,
# so the worst mistake is helpers that find nothing.
asks_fact() {
    case " $(printf '%s' "$QUESTION" | tr '[:upper:]' '[:lower:]' | tr -cs '[:alnum:]' ' ') " in
        *" how "*) return 1 ;;
        " why did we "*|" why do we "*) return 0 ;;   # before " we do ": "why did we do X"
        *" procedure"*|*" step"*|*" way to "*|*" command"*|*" should "*|*" to do "*|*" i "*|*" we do "*) return 1 ;;
        " why "*|" what "*|" who "*|" when "*|" where "*|" which "*|" did "*|" has "*|" have "*|" was "*|" were "*) return 0 ;;
    esac
    return 1
}

# The library, plus the drafts as one more store. Those get an index of their
# own: the usual one is shared with lookups that must not see drafts.
SPEC="$(_stores_resolve_roots_spec)"
INDEX=()
[ ! -d "$HD_DIR/$HD_NEW" ] || { SPEC="$SPEC:$HD_DIR"; INDEX=(--index-dir "$HD_DIR/index"); }

if ! OUT="$(CODEX_STORE_ROOTS="$SPEC" bash "$SCRIPT_DIR/how-do-i.sh" --json --question "$QUESTION" ${INDEX[@]+"${INDEX[@]}"} \
        --answer-prompt "$SCRIPT_DIR/../skills/how-do-i/references/answer.prompt.md")"; then
    log_open '[]' '["lookup failed: the library could not be searched"]'
    echo "The lookup failed, so this does not mean the library has nothing. Logged as ${ID:-nothing}." >&2
    exit 1
fi

if [ "$(jq -r '.not_found // false' <<<"$OUT")" = "true" ]; then
    ANSWER="Our library has nothing on this: no record covers this question."
    RECORDS='[]'
    KIND="new: a procedure for: "; ! asks_fact || KIND="gap: "
    MISSING="$(jq -nc --arg m "$KIND$QUESTION" '[$m]')"
else
    ANSWER="$(jq -r .answer <<<"$OUT")"
    # Only ids that were really retrieved count: a cited id may be invented.
    RECORDS="$(jq -c '(.answer | [scan("(?m)^\\W*SOURCES:.*$")] | last // "") as $s
        | [.resolved_ids[] | select(. as $id | $s | [splits("[^A-Za-z0-9._-]+") | rtrimstr(".")] | index($id))]' <<<"$OUT")"
    # null = the reply had no MISSING list at all, which is not "nothing missing".
    MISSING="$(jq -c '.answer | if test("(?m)^\\W*MISSING:") then
            [splits("(?m)^\\W*MISSING:")] | last
            | [splits("\n") | capture("^[\\s*-]*(?:[0-9]+[.)]\\s*)?(?<t>.*?)\\s*$").t // "" | select(. != "")]
            | map(select(test("^(new|outdated|gap):"))) as $items
            | if ($items | length) > 0 then $items elif any(test("^nothing\\b"; "i")) then [] else null end
        else null end
        # Only procedures get updated; a replaced decision is history.
        | if . == null then . else map(select(startswith("outdated:") and (startswith("outdated: proc.") | not) | not)) | .[:3] end' <<<"$OUT")"
fi

# Said by this script and not left to the model: which drafts were read, and the
# changes proposed for the procedures used. Those count as used records too, and
# need somebody to try them, not a second proposal for the same procedure.
NOTES="$(jq -r '.resolved_ids[]? | select(startswith("draft."))' <<<"$OUT" | while IFS= read -r d; do
    printf '%s is not checked yet: read it first, and check that it is safe and fits before you run it. %s\n' "$d" "$(hd_file "$d")"
done)"
while IFS= read -r rec; do
    for d in $(hd_changes "$rec"); do
        NOTES="${NOTES:+$NOTES

}$rec has a proposed change, $d, NOT CHECKED YET. Read it first, and check that it is safe and fits before you use it.
$(hd_print "$d")"
        RECORDS="$(jq -c --arg d "$d" '. + [$d]' <<<"$RECORDS")"
        REST="$(jq -c --arg p "outdated: $rec:" 'if . == null then . else map(select(startswith($p) | not)) end' <<<"$MISSING")"
        [ "$REST" = "$MISSING" ] || { MISSING="$REST"; NOTHING="Nothing missing that is not proposed above."; }
    done
done < <(jq -r '.[]' <<<"$RECORDS")

printf '%s\n\n' "$ANSWER"
[ -z "$NOTES" ] || printf '%s\n\n' "$NOTES"
if [ "$MISSING" = "null" ]; then
    log_open "$RECORDS" '[]'
    echo "The librarian did not say whether anything is missing: check the steps before you trust them."
else
    log_open "$RECORDS" "$MISSING"
    if [ "$MISSING" = "[]" ]; then
        echo "${NOTHING:-Nothing missing.}"
    elif asks_fact && jq -e 'all(startswith("gap:"))' <<<"$MISSING" >/dev/null; then
        echo "Nobody wrote that down. Do not guess it. Once you know it for sure, save it with /update-records."
    elif [ -n "$ID" ]; then
        # Own process group, no inherited pipes: the asker's call returns at once.
        LOG_FILE="$(procedures_state_dir)/how-do-i-helpers.log"
        detach="nohup"; command -v setsid >/dev/null 2>&1 && detach="setsid"
        (umask 077; mkdir -p "${LOG_FILE%/*}"; $detach bash "$SCRIPT_DIR/how-do-i-fill.sh" "$ID" </dev/null >>"$LOG_FILE" 2>&1 &)
        cat <<TXT
Something is missing, so helpers are looking now. Do not wait: carry on with what you have.
To get the second answer, run this in the background (run_in_background: true):
  bash "$PROMISES" wait $ID
TXT
    fi
fi
[ -n "$ID" ] || exit 0
cat <<TXT

You now owe one line. When you know how it went, run:
  bash "$PROMISES" close $ID worked "<what proves it>"
(or did-not-work / changed, with what was different)
TXT
