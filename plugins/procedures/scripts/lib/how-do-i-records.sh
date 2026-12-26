#!/usr/bin/env bash
# how-do-i-records.sh — how the /how-do-i loop touches a PROCEDURE.md: find it
# by id, print what stage two wrote, take the "not checked yet" mark off, commit.
# Source after lib/stores.sh, with SCRIPT_DIR set to scripts/.

# The first words of the marker line. Records carry it, the answer prompt
# repeats it to the asker, hr_unmark deletes it.
HR_MARK="> Not checked yet"

# hr_find <proc-id> — "<root><TAB><path>" of a procedure, or 1.
hr_find() {
    local r d f
    while IFS= read -r r; do
        [ -n "$r" ] || continue
        d="$(stores_records_dir "$r")"
        case "$d" in /*) ;; *) d="$r/$d" ;; esac
        [ -d "$d/procedures" ] || continue
        f="$(grep -rlxF --include=PROCEDURE.md "id: $1" "$d/procedures" 2>/dev/null | head -n 1)"
        # Some procedures are filed under their id's slug instead.
        [ -n "$f" ] || f="$(grep -rlxF --include='*.md' "id: $1" "$d/procedures" 2>/dev/null | head -n 1)"
        [ -z "$f" ] || { printf '%s\t%s\n' "$r" "$f"; return 0; }
    done < <({ _stores_resolve_roots_spec; echo; } | tr ':' '\n')
    return 1
}

# hr_commit <root> <what> <why> <evidence> <abs-path..> — the plugin's own
# commit gate. Non-zero leaves the files in place, uncommitted.
# Never pushes: a push would share text nobody has tried, and with it every
# other unpushed commit in that library.
hr_commit() {
    local root="$1" what="$2" why="$3" evidence="$4" paths="" f
    shift 4
    git -C "$root" rev-parse --git-dir >/dev/null 2>&1 || return 0
    for f in "$@"; do [ ! -f "$f" ] || paths="$paths ${f#"$root"/}"; done
    # stderr only: that is where the gate says why it refused.
    # shellcheck disable=SC2069
    CODEX_ROOT="$root" COMMIT_RECORDS_NO_PUSH=1 bash "$SCRIPT_DIR/commit-records.sh" --root "$root" --paths "$paths" \
        --what "$what" --why "$why" --source "/how-do-i" --evidence "$evidence" 2>&1 >/dev/null
}

# hr_log_evolution <PROCEDURE.md> <text> — newest first, as /evolve-procedure asks.
hr_log_evolution() {
    local f="${1%/*}/EVOLUTION.md" line
    line="- $(date -u +%Y-%m-%d) — $(printf '%s' "$2" | tr '\n' ' ')"
    [ -f "$f" ] || return 0
    LINE="$line" awk '!done && /^- / { print ENVIRON["LINE"]; done = 1 } { print } END { if (!done) print ENVIRON["LINE"] }' \
        "$f" > "$f.tmp.$$" && mv "$f.tmp.$$" "$f"
}

# hr_print <proc-id> <promise-id> — the part stage two wrote, without frontmatter.
hr_print() {
    local f
    f="$(hr_find "$1" | cut -f2)"; [ -n "$f" ] || { echo "(record $1 not found)"; return 0; }
    printf 'File: %s\n\n' "$f"
    if grep -q "^## Proposed change ($2)" "$f"; then
        awk -v h="## Proposed change ($2)" 'index($0, "## Proposed change (") == 1 { on = (index($0, h) == 1) } on' "$f"
    else
        awk 'n >= 2; /^---$/ { n++ }' "$f"
    fi
}

# hr_keep <dir> <file..> / hr_undo <root> <dir> <file..> — copy files before
# writing, and put them back when the commit gate refuses: retrieval reads the
# working tree, so refused text must not stay there. A copy, not git checkout,
# which would drop other people's uncommitted edits.
hr_keep() {
    local d="$1" f; shift
    for f in "$@"; do rm -f "$d/keep-${f##*/}"; [ ! -f "$f" ] || cp -p "$f" "$d/keep-${f##*/}"; done
}
hr_undo() {
    local root="$1" d="$2" f; shift 2
    for f in "$@"; do
        if [ -f "$d/keep-${f##*/}" ]; then cp -p "$d/keep-${f##*/}" "$f"; else rm -f "$f"; fi
        git -C "$root" reset -q -- "$f" 2>/dev/null
        rmdir "${f%/*}" "$(dirname "${f%/*}")" 2>/dev/null
    done
    return 0
}

# hr_save <root> <dir> <what> <why> <evidence> <file..> — commit, or undo. Prints
# the gate's reason.
hr_save() {
    local root="$1" d="$2" err; shift 2
    err="$(hr_commit "$root" "$@")" && return 0
    printf '%s' "$err"
    [ -n "$(git -C "$root" status --porcelain -- "${@:4}" 2>&1)" ] || return 0
    hr_undo "$root" "$d" "${@:4}"
    return 1
}

# hr_unmark <proc-id> <promise-id> <proof> — a use that worked: drop the mark it
# proves and log the proof. That is the change written for this promise if the
# record has one, else the mark on a whole draft, which becomes active. Changes
# proposed for other promises keep theirs. Silent when there is no such mark.
hr_unmark() {
    local hit root f e keep why
    hit="$(hr_find "$1")" || return 0
    root="${hit%%$'\t'*}"; f="${hit#*$'\t'}"; e="${f%/*}/EVOLUTION.md"
    keep="$(mktemp -d)" || return 1
    hr_keep "$keep" "$f" "$e"
    awk -v m="$HR_MARK" -v own="## Proposed change ($2)" '
        NR == FNR { if (index($0, own) == 1) has = 1; next }
        index($0, "## Proposed change (") == 1 { in_change = 1; mine = (index($0, own) == 1) }
        { hit = has ? (in_change && mine) : !in_change }
        /^---$/ { n++ }
        n == 1 && !has && $0 == "status: draft" { print "status: active"; next }
        hit && index($0, m) == 1 { next }
        hit && has && index($0, own) == 1 { sub(/^## Proposed change/, "## Change") }
        { print }' "$f" "$f" > "$keep/new"
    if [ "$(grep -c "^$HR_MARK" "$f")" -ne "$(grep -c "^$HR_MARK" "$keep/new")" ]; then
        cat "$keep/new" > "$f"
        hr_log_evolution "$f" "checked: worked for $2. Proof: $3"
        if why="$(hr_save "$root" "$keep" "1 procedure checked" "first use of $1 worked" "$2: $3" "$f" "$e")"; then
            printf '%s is now marked as checked. %s\n' "$1" "$why"
        else
            printf '%s keeps its mark, the change could not be saved: %s\n' "$1" "$why"
        fi
    fi
    rm -rf "$keep"
}
