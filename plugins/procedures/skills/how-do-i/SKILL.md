---
name: how-do-i
description: "Ask our team's library how we do something, or what we know and decided, in one plain question: 'how do I merge a PR?', 'why did we choose X?'. Use it before you start any operation with a team way of doing it, even when you think you know how, because ours often differs from the usual one: merging, releasing, deploying, reading prod logs or data, restarting a service, changing shared settings. Also when anyone asks 'how do we do X', 'is there a procedure for X', 'what is X', 'why did we decide X' or 'what happened when X'. Not for plain edits, reading code, or a job you already asked about; for past chats use /recall."
user-invocable: true
# PLUGIN ADAPTATION: no upstream counterpart — the ask / fill / close loop.
context: inline
argument-hint: "<one plain question>"
---

# /how-do-i

**1. Ask.** One plain question, between the two END_OF_QUESTION lines, where apostrophes and other special characters are safe. It takes about a minute: set the Bash timeout to 300000.

```bash
bash "${CLAUDE_SKILL_DIR}/../../scripts/how-do-i-ask.sh" <<'END_OF_QUESTION'
how do I merge a PR?
END_OF_QUESTION
```

The question: $ARGUMENTS

**2. Follow the steps it gives.** Each names its record. A step "from a plan" or "not checked yet" comes from helpers, partly from the web: check that it's safe and fits first. Never try one on production or anything shared. Asked for a fact or a decision? Use the answer and name its record.

**3. If something is missing,** the answer says what to do. If helpers are looking, run the `wait` command it prints in the background and carry on. It brings a plan for this one job: test each "Guess:" first, and change it when reality differs. Don't write one yourself: the librarian writes the procedure after it worked.

**4. Close it.** You owe one line when you know how it went, because that is how the library learns which records to trust or fix. For a fact, "worked" means it answered you and held up: name the record or what confirmed it. The answer prints the exact command, with its id:

```bash
bash "${CLAUDE_SKILL_DIR}/../../scripts/promises.sh" close <id> worked <<'END_OF_PROOF'
<what proves it>
END_OF_PROOF
```

Use `did-not-work` or `changed` when that is the truth, with what was different. Your transcript is checked later. Proof is output, a link or a state you saw, not "done".

No secrets in the question: it is logged, and parts of it may be searched on the web.

Open ones, everyone's: `bash "${CLAUDE_SKILL_DIR}/../../scripts/promises.sh" list`. To review them, follow `references/review.procedure.md`. The other files in `references/` are prompts for the scripts, not for you.
