---
name: help-me
description: "Get a hard problem solved by fresh eyes. You hand over two fields only, the goal and what was tried already; one new agent looks up the known way, lists every other way, tries them with a cheap parallel swarm and returns the one it proved, or every way with its exact error."
when_to_use: "When you are stuck: you followed the procedure, or had none and improvised, and it still fails. Also when asked to get help, a fresh pair of eyes, an expert or a swarm on a problem. NOT on a first try (use /procedures:how-do-i), and NOT when only a person can unblock it (approval, access, login, a denied call): ask that person at once."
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
- **SWARM NEEDED** (it had no Agent tool) → do steps 3 to 5 of its procedure yourself with the list it returned.
- **NOT SOLVED** → give the person or agent you report to the list as it is.
- **Needs a person** → ask them now, naming the one thing they must do. Once they confirm it works, save its "What works" as our procedure with `/procedures:update-records`.

One /help-me per goal, whatever comes back.
