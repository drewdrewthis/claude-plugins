#!/usr/bin/env bash
# headless.sh — the one way /how-do-i starts a model: a bounded `claude -p` call.
# Source it, then:
#   printf '%s' "$prompt" | headless <model> <out-file> <tools> [claude args..]
#   headless_text <out-file> / headless_json <out-file>
#   headless_call <model> <tools> [claude args..]   reply JSON on stdout, exit
#                                                   code of the client
#
# <tools> is the complete list ("" for none). --tools covers only the built-in
# ones, so --strict-mcp-config keeps the person's MCP servers and connectors out.
# No skills, saved transcript or hooks of their own either (hooks set by the
# organisation still run). HOWDOI_HELPER=1 makes how-do-i-ask.sh refuse, so a
# helper can never ask in turn. Permission mode dontAsk denies whatever is not
# allowed, and file reads stay inside the cwd and the --add-dir directories.
#
# Env: HOWDOI_CLAUDE_BIN (may be several words), HOWDOI_CALL_SECS (default 420).

headless_call() {
    local model="$1" tools="$2" secs="${HOWDOI_CALL_SECS:-420}" limit cmd
    shift 2
    # macOS has no timeout; an alarm set before exec does the same.
    if command -v timeout >/dev/null 2>&1; then limit=(timeout --kill-after=20 "$secs")
    else limit=(perl -e 'alarm shift; exec @ARGV' "$secs"); fi
    read -r -a cmd <<<"${HOWDOI_CLAUDE_BIN:-claude}"
    HOWDOI_HELPER=1 CLAUDE_CODE_DISABLE_CLAUDE_MDS=1 "${limit[@]}" "${cmd[@]}" -p --output-format json \
        --model "$model" --strict-mcp-config --no-session-persistence --disable-slash-commands \
        --settings '{"disableAllHooks":true,"permissions":{"blockReadsOutsideWorkingDirectories":true}}' \
        --permission-mode dontAsk --tools "$tools" "$@"
}

headless() {
    local model="$1" out="$2"
    shift 2
    headless_call "$model" "$@" > "$out" 2> "$out.err" || return 1
    [ "$(jq -r '.is_error == true' "$out" 2>/dev/null)" = "false" ]
}

headless_text() { jq -r '.result // ""' "$1" 2>/dev/null; }

# The reply as one JSON object: structured output when the endpoint gives it,
# else the text without its code fence. Empty when it is neither.
headless_json() {
    jq -c '(.structured_output // (.result // "" | gsub("^\\s*```(json)?\\s*|\\s*```\\s*$"; "") | fromjson?))
        | objects' "$1" 2>/dev/null
}
