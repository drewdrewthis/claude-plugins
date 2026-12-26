#!/usr/bin/env bash
# turn-state-record.sh — PostToolUse hook (matcher: Skill).
#
# SINGLE RESPONSIBILITY: record that a per-turn invariant was satisfied — it
# records for every gate, not one.
#
# PostToolUse(Skill) fires when the Skill tool RETURNS, which is before the
# skill's own body has finished acting. That ordering is deliberate: calling
# Skill(what-do-i-know) marks the flag before its own pipeline run and any
# subagent dispatch, so the gate does not deny the skill mid-execution.
#
# NAMESPACE-QUALIFIED NAMES TOO. The Skill tool passes tool_input.skill through
# verbatim, and a namespaced invocation (Skill(procedures:what-do-i-know)) arrives as
# "<plugin>:<name>" rather than the bare name — so the case arms match both the
# bare form AND this plugin's own "procedures:" prefix. Still not a bare
# wildcard: an unrelated `evil:what-do-i-know` must not satisfy the invariant, so
# only THIS plugin's namespace ("procedures") is accepted, not `*:what-do-i-know`.
#
# PLUGIN ADAPTATION: owner-directed (dec.2026-11-26-agent-system-revamp-steps-3-6):
# the am-i-done alias is removed; /how-do-i is back as a skill of its own, so a
# lookup through it or through what-do-i-know marks the same KEY. The KEY names (how_do_i, am_i_done)
# and the gate names stay — they are state and machinery, not skill names.
#
# FAIL-OPEN: no jq, unparseable payload, unwritable state => exit 0 silently.
# A failed record means a gate asks again, which is recoverable; a crash here
# is not.

set -uo pipefail

INPUT="$(cat 2>/dev/null || true)"
command -v jq >/dev/null 2>&1 || exit 0

TOOL_NAME="$(printf '%s' "$INPUT" | jq -r '(.tool_name // .tool) // empty' 2>/dev/null || true)"
[ "$TOOL_NAME" = "Skill" ] || exit 0

SKILL="$(printf '%s' "$INPUT" | jq -r '(.tool_input.skill // .input.skill) // empty' 2>/dev/null || true)"
case "$SKILL" in
    how-do-i|procedures:how-do-i|what-do-i-know|procedures:what-do-i-know) KEY="how_do_i" ;;
    adherence-check|procedures:adherence-check) KEY="am_i_done" ;;
    *) exit 0 ;;
esac

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd 2>/dev/null)" || exit 0
# shellcheck source=lib/turn-state.sh
. "$SCRIPT_DIR/lib/turn-state.sh" 2>/dev/null || exit 0

ts_mark "$(ts_session_id "$INPUT")" "$KEY"

exit 0
