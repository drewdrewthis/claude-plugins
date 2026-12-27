#!/usr/bin/env bash
# how-do-i-drafts.sh — where /how-do-i keeps what its helpers write. Never in a
# library: those are shared git checkouts, full of other people's unfinished
# edits, and pushed by the next ordinary save. Source after lib/stores.sh.
#
#   <state>/how-do-i-drafts/records/procedures/<promise>.md   a plan for that one
#                                      job. Not a procedure: nobody has done it yet.
#                                      The folder keeps its name for older files.
#   <state>/how-do-i-drafts/changes/<promise>.md              a proposed change; its
#                                      `changes:` line names the procedure it is for
#
# The id is draft.<promise>, so it can clash with no record and no other helper.
# Only how-do-i-ask.sh reads the folder as a store. A file leaves it when the
# librarian has written up a plan that worked, or applied a change, and deletes it.

HD_DIR="$(procedures_state_dir)/how-do-i-drafts"
# The override renames the records folder of every store, this one included.
HD_NEW="${CODEX_RECORDS_DIR:-records}/procedures"
# One symlink to the pid of each running helper: slot-<n>, and one per promise.
# shellcheck disable=SC2034  # read by the scripts that source this
HD_JOBS="$(procedures_state_dir)/how-do-i-helpers"
# shellcheck disable=SC2034
HD_MARK="> Not checked yet"
# shellcheck disable=SC2034
HD_PLAN_MARK="> Plan, not a procedure"

# hd_stdin — the text on stdin. Nothing when that is a terminal, or a pipe that
# stays open: a caller that forgot its text must get an error, not a hang.
hd_stdin() {
    local text=""
    [ -t 0 ] || IFS= read -r -d '' -t 5 text || [ "$?" -le 128 ] || return 0
    printf '%s' "$text"
}

# hd_save <$HD_NEW|changes> <promise-id> — stdin becomes the plan or the change.
# Written aside and renamed, so a reader never sees half a file.
hd_save() (
    umask 077
    mkdir -p "$HD_DIR/$1" && cat > "$HD_DIR/$1/$2.tmp.$$" && mv "$HD_DIR/$1/$2.tmp.$$" "$HD_DIR/$1/$2.md"
)

# hd_file <draft-id> — its path, or 1.
hd_file() {
    local f
    [[ "$1" =~ ^draft\.hdi-[0-9a-f-]+$ ]] || return 1
    for f in "$HD_DIR/$HD_NEW/${1#draft.}.md" "$HD_DIR/changes/${1#draft.}.md"; do
        [ ! -f "$f" ] || { printf '%s\n' "$f"; return 0; }
    done
    return 1
}

# hd_print <draft-id> — where it is, then its text without the frontmatter.
hd_print() {
    local f
    f="$(hd_file "$1")" || { echo "($1 is no longer in the drafts: look for it in the library)"; return 0; }
    printf 'File: %s\n\n' "$f"
    awk 'n >= 2; /^---$/ { n++ }' "$f"
}

# hd_changes <proc-id> — ids of the changes proposed for that procedure.
hd_changes() {
    grep -rlxF --include='*.md' "changes: $1" "$HD_DIR/changes" 2>/dev/null | sort | sed 's|.*/|draft.|; s|\.md$||'
}
