#!/usr/bin/env bash
# headless.sh — one bounded `claude -p` call for the /how-do-i helpers and the
# review. Source it, then:
#   printf '%s' "$prompt" | headless <model> <out-file> [claude args..]
#   headless_text <out-file> / headless_json <out-file>
#
# No MCP servers, skills, saved transcript or hooks of the person's own (hooks set
# by the organisation still run). HOWDOI_HELPER=1 makes how-do-i-ask.sh refuse, so a helper
# can never ask in turn. Permission mode dontAsk denies whatever is not allowed,
# and file reads stay inside the cwd and the --add-dir directories.
#
# Env: HOWDOI_CLAUDE_BIN (as how-do-i.sh), HOWDOI_CALL_SECS (default 420).

headless() {
    local model="$1" out="$2" secs="${HOWDOI_CALL_SECS:-420}" limit cmd
    shift 2
    # macOS has no timeout; an alarm set before exec does the same.
    if command -v timeout >/dev/null 2>&1; then limit=(timeout --kill-after=20 "$secs")
    else limit=(perl -e 'alarm shift; exec @ARGV' "$secs"); fi
    read -r -a cmd <<<"${HOWDOI_CLAUDE_BIN:-claude}"
    HOWDOI_HELPER=1 CLAUDE_CODE_DISABLE_CLAUDE_MDS=1 "${limit[@]}" "${cmd[@]}" -p --output-format json --model "$model" \
        --no-session-persistence --strict-mcp-config --disable-slash-commands \
        --settings '{"disableAllHooks":true,"permissions":{"blockReadsOutsideWorkingDirectories":true}}' --permission-mode dontAsk "$@" > "$out" 2> "$out.err" || return 1
    [ "$(jq -r '.is_error == true' "$out" 2>/dev/null)" = "false" ]
}

headless_text() { jq -r '.result // ""' "$1" 2>/dev/null; }

# The reply as one JSON object: structured output when the endpoint gives it,
# else the text without its code fence. Empty when it is neither.
headless_json() {
    jq -c '(.structured_output // (.result // "" | gsub("^\\s*```(json)?\\s*|\\s*```\\s*$"; "") | fromjson?))
        | objects' "$1" 2>/dev/null
}
