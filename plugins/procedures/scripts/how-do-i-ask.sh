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
# Usage: how-do-i-ask.sh "<question>"
# Exit: 0 answered (also when nothing was found), 1 lookup failed, 2 usage.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROMISES="$SCRIPT_DIR/promises.sh"
# shellcheck source=lib/stores.sh
source "$SCRIPT_DIR/lib/stores.sh"
# shellcheck source=lib/how-do-i-records.sh
source "$SCRIPT_DIR/lib/how-do-i-records.sh"

[ -z "${HOWDOI_HELPER:-}" ] || { echo "how-do-i: a helper may not ask the library again" >&2; exit 1; }
case "${1:-}" in -h|--help) sed -n '2,15p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;; esac
[ "$#" -eq 1 ] && [ -n "$(printf '%s' "$1" | tr -d '[:space:]')" ] \
    || { echo 'Usage: how-do-i-ask.sh "<question>"' >&2; exit 2; }

QUESTION="$(printf '%s' "$1" | bash "$PROMISES" scrub)" || exit 1

log_open() { # <records-json> <missing-json>
    ID="$(bash "$PROMISES" open "$QUESTION" "$1" "$2")" && [ -n "$ID" ] \
        || { ID=""; echo "how-do-i: WARNING: could not log this question" >&2; }
}

if ! OUT="$(bash "$SCRIPT_DIR/how-do-i.sh" --json --question "$QUESTION" \
        --answer-prompt "$SCRIPT_DIR/../skills/how-do-i/references/answer.prompt.md")"; then
    log_open '[]' '["lookup failed: the library could not be searched"]'
    echo "The lookup failed, so this is NOT a sign that the library has nothing. Logged as ${ID:-nothing}." >&2
    exit 1
fi

if [ "$(jq -r '.not_found // false' <<<"$OUT")" = "true" ]; then
    ANSWER="Our library has nothing on this: no record covers this question."
    RECORDS='[]'
    MISSING="$(jq -nc --arg q "$QUESTION" '["new: a procedure for: " + $q]')"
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

# A procedure that already has an untried proposed change needs somebody to try
# it, not a second proposal every time it is asked about.
if [ "$MISSING" != "null" ]; then
    while IFS= read -r rec; do
        f="$(hr_find "$rec" | cut -f2)"
        [ -n "$f" ] && grep -q "^$HR_MARK" "$f" || continue
        MISSING="$(jq -c --arg p "outdated: $rec:" 'map(select(startswith($p) | not))' <<<"$MISSING")"
        NOTE="$rec has a proposed change nobody has tried yet. If you try it, close with proof."
    done < <(jq -r '.[] | capture("^outdated: (?<id>[A-Za-z0-9._-]+):").id' <<<"$MISSING")
fi

printf '%s\n\n' "$ANSWER"
[ -z "${NOTE:-}" ] || printf '%s\n\n' "$NOTE"
if [ "$MISSING" = "null" ]; then
    log_open "$RECORDS" '[]'
    echo "The librarian did not say whether anything is missing: check the steps before you trust them."
else
    log_open "$RECORDS" "$MISSING"
    if [ "$MISSING" = "[]" ]; then
        echo "Nothing missing."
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
