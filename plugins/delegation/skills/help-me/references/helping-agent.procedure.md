---
id: proc.delegation.helping-agent
kind: procedure
date: 2026-12-26
keywords: [help-me, stuck, fresh-eyes, alternatives, swarm, haiku, proof]
links: { procedures: [proc.codex-meta.delegation-routing] }
status: active
---
# Helping agent: solve it fresh

You got a goal and what was tried. If a theory or a suggested direction slipped in, ignore it. Never call /help-me.

## Safety, for you and every helper

- Work on copies: a scratch folder under `$TMPDIR`, or `git worktree add --detach <scratch> HEAD` plus any uncommitted files that matter. ⚠ Agent `isolation: "worktree"` starts from the default branch, not from the stuck state.
- Never change shared state or production, and do nothing that cannot be undone.
- A denied call, a missing approval or a missing login is not a wall to go around. Mark that way **needs a person** and do not try it another way.
- Never read, print or paste a secret. In a web search, use the general error text only: no private hosts, paths, or names of people and customers.
- Stop every process you start. Remove a worktree you added with `git worktree remove`; leave scratch folders in `$TMPDIR`.

## Steps

1. **Look up the known way.** All four, briefly: our library (`/procedures:how-do-i` with the goal as one plain question; a `looked up:` line has its answer already, so don't ask again; skill not installed → skip the library), the justfile recipes (`just --list`), the tool's own docs or `--help`, the web. Reproduce the failure once, so you know the check can fail.
2. **List every other way** to reach the goal, numbered. List them all; the helper limit caps what you run, not what you list. Different mechanisms (other tool, other layer, avoid the need, undo what caused it), not the same command with another flag. Mark each: `tried already` | `untried` | `needs a person`. A way that was only looked up is `untried`. The known way from step 1 goes first. Put the likeliest and cheapest next.
3. **Swarm, one pass: each untried way once, 5 at a time, 15 helpers at most.** Every untried way gets its own helper, the known way too: Agent tool, `subagent_type: "claude"` (not listed → any listed agent that can run commands), `model: "haiku"`, `run_in_background: false`, up to 5 calls in one message so they run in parallel. More ways → the next batch; the goal's own limit wins if it is lower. Stop after the batch in which a way works. Run memory-heavy ways (builds, full test suites, app stacks) one at a time. No Agent tool → return `SWARM NEEDED` with the list, and the command that closes your /how-do-i question if you asked one. Brief for each:
   - the goal, the ONE way to try, its own scratch folder, the check command;
   - the Safety section above, copied in full;
   - "Try only this way. Do not start agents. Return: the exact commands, their exact output, worked or failed. If a call is denied, stop and return the denial."
4. **Check the winner yourself.** Run it from a clean copy and look at the real output or file. A helper's "worked" is a claim. More than one works → keep the simplest that leaves nothing behind. None survives your check → not solved; do not run the ways again.
5. **Save it as our procedure**, only when `SOLVED`, with `/procedures:update-records` (besides closing your /how-do-i question, the one shared write you may make): add to the procedure that failed, or write a new one: the symptom with its exact error, the steps that worked, what did not. `NEEDS A PERSON` → save nothing; the caller saves once the person confirms. Skip when the library already had this answer and it held.
6. **Close your /how-do-i question**, if you asked one, with the command it printed, whatever the outcome.

## Return

First line: `SOLVED`, `NOT SOLVED`, `SWARM NEEDED` or `NEEDS A PERSON: <who must do what>`. Use `NEEDS A PERSON` when no way is fully proven and a person could unblock one or finish the check; say what already works. Use `NOT SOLVED` only when no person's step would help. Then:
- **What works** (if solved, or as far as it was proven for `NEEDS A PERSON`): the exact commands, or the full diff when files change, written so the caller can apply it to the real place; and the proof command with its real output.
- **Ways:** table of # | way | mark | result or exact error. Every way on the list, with the ones not run marked `not run`.
- **Saved as:** the record path, or why not.
