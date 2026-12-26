---
name: how-do-i
description: "Ask our library how to do something, in one plain question, BEFORE you do it: 'how do I merge a PR?', 'how do I read prod logs?'. Use whenever you or the user ask 'how do we do X' or 'is there a procedure for X', and whenever you are about to do an operation others here have done before. Gives the steps, the records they come from and what is missing; helpers then look for what is missing. For facts and history (why did we decide X) use /what-do-i-know."
user-invocable: true
# PLUGIN ADAPTATION: no upstream counterpart — the ask / fill / close loop.
context: inline
argument-hint: "<one plain question>"
---

# /how-do-i

**1. Ask.** One plain question, in single quotes. It takes about a minute, so set the Bash timeout to 300000.

```bash
bash "${CLAUDE_SKILL_DIR}/../../scripts/how-do-i-ask.sh" 'how do I merge a PR?'
```

The question: $ARGUMENTS

**2. Follow the steps it gives.** Each names its record. A step marked "not checked yet" was written by helpers, partly from the web: read it first, and check that it's safe and fits before you run it. Never try one out on production or anything shared.

**3. If something is missing,** helpers are already looking. Run the `wait` command it prints in the background and carry on. The second answer comes to you later.

**4. Close it.** You owe one line when you know how it went. The answer prints the exact command, with its id:

```bash
bash "${CLAUDE_SKILL_DIR}/../../scripts/promises.sh" close <id> worked "<what proves it>"
```

Use `did-not-work` or `changed` when that is the truth, with what was different. It is checked against your transcript later. Proof is output, a link or a state you saw, not "done".

No secrets in the question. Your open ones: `promises.sh list`. Reviewing everyone's: `references/review.procedure.md`.
