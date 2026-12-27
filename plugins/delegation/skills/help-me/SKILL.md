---
name: help-me
description: "Get unstuck: a fresh agent that does not share your theory looks up the known way, tries the other ways in parallel on copies, and returns the one it proved, or the list of every way it found, with the exact error of each one it ran. You hand over only the goal and what was tried."
when_to_use: "Use when two different tries at the same goal have failed, the same error is back after a fix, or you are about to try one more variation, even if you feel sure of it: that is usually the theory that has you stuck. Also when asked for fresh eyes, an expert or a swarm. Not on a first try (use /procedures:how-do-i), nor when only a person can unblock it (approval, access, login, a denied call): ask them at once."
user-invocable: true
argument-hint: "goal: <what must be true> / what was tried already: <each try + its exact error>"
---

# /help-me: two fields in, a proven answer out

## 1. Fill in two fields

```
goal: <what must be true at the end, the check that shows it, and any limit already set on the work>
what was tried already:
- <exact command or change> -> <exact error or output, copied, not retold>
- looked up: /how-do-i "<your question>" -> <its answer, copied> (only if you asked it)
```

Example:

```
goal: a PNG screenshot of http://localhost:3000 exists at $TMPDIR/shot.png and shows the page. Limit: no new global installs.
what was tried already:
- `npx playwright screenshot http://localhost:3000 $TMPDIR/shot.png` -> `Socket path too long`
- same command with `--browser firefox` -> `Socket path too long`
```

Take them from `$ARGUMENTS`; fill gaps from this conversation. Include the paths, versions and environment the tries ran in: the helper sees nothing else.

**Strip, even when you are sure:** why you think it fails, what you suspect, what to look at next, which way you prefer, "I think", "probably", "maybe". It fails because you are stuck on a theory; do not pass it on. Never paste a secret.

| Leave out | Write |
|---|---|
| "The cache is probably stale, look at the lockfile" | `pnpm install` -> `ERR_PNPM_OUTDATED_LOCKFILE ...` |

## 2. Start ONE fresh agent

Agent tool, `subagent_type: "claude"`, `model: "opus"` (type not listed → any listed agent that can run commands and start agents; never `fork`, it carries your theory along). The prompt is these lines and nothing more:

```
Read ${CLAUDE_SKILL_DIR}/references/helping-agent.procedure.md and follow it.
goal: ...
what was tried already: ...
```

No Agent tool here → you are too deep to start one: return the two fields to whoever started you and ask them to run /help-me.

## 3. Use what comes back

- **SOLVED** → it was proven on a copy: apply its "What works" where you work, run its proof command there yourself, then carry on. Proof fails there → correct the record it saved, and report the exact error to the person or agent you report to.
- **SWARM NEEDED** (it had no Agent tool) → do steps 3 to 6 of its procedure yourself with the list it returned.
- **NOT SOLVED** → give the person or agent you report to the list as it is.
- **Needs a person** → ask them now, naming the one thing they must do. Once they confirm it works, save its "What works" plus what the person did as our procedure with `/procedures:update-records`.

One /help-me per goal: it already listed every way it could find, so a second run mostly repeats the same list. Come back only with something new, such as access you did not have.
