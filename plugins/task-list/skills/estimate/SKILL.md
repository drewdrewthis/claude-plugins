---
name: estimate
description: Budget active minutes and tokens for a task before you start it, track them, and learn from the miss. Use before you give anyone a time, a deadline, an ETA or a plan, before you start or hand out work longer than a few minutes, and whenever you are about to say "tonight", "tomorrow" or "later".
---

# Estimate

You are not a human workday. You write about 1,000 tokens in 7 seconds; the rest of a task is tool calls, tests and waiting. Most finished tasks on the first box took 3 to 30 active minutes, half of them under 7. Start from finished tasks, never from how long a person would need.

The command is `~/.claude/hooks/checker/task.sh`, the same list as the task-list skill. `task.sh add` the task first: that gives the T-number. Lost the thread? `task.sh list` shows the latest finish and the cap.

## Before

1. Say what done means in one line, test and review included.
2. Run `task.sh calib <kind>`. Kinds: answer, check, code, ops, research, triage, write. "Half in" is your likely, "80% in" is your conservative. If the line says `seed of`, use the seed's two numbers, even when your own stand beside them. Use them as they are. Change them only when a finished task you can name (it lists your last 3) shows this one is different: "it sounds big" is not a reason, agents guess 3 to 4 times too long.
3. Bigger than one kind of work? Split it, estimate each part, add them up. Parts that run in parallel count once.
4. Record it, in a call of its own before the first edit (the clock starts there):
   `task.sh estimate T12 --kind code --active 20-45m --tokens 60k-150k --basis "T9, same kind of fix, took 32m"`
   - likely = you would finish by then half the time; conservative = 8 times out of 10 (`--sure` if not 80).
   - `--cap` is where you stop and replan (default: the conservative end). `--worker` names a helper who does it.
5. Then tell people the finish, before you start, as a clock time with its range: "done about 15:10, 15:35 at the latest". Times print in the machine's zone: convert them to the reader's.

## Start now

- The command starts the task. That is the default.
- Later needs a reason with a name: `--wait 20m --on "CI run of PR 85"`, a busy slot or a missing answer. Then set the wake with `task.sh block T12 --on "..." --in 20m`, and `task.sh start T12` when it clears. A plain `block` sets a 2h wake; `--in` changes it.
- Waiting is not work: keep it out of `--active`. "Tonight" and "tomorrow" are not estimates.

## During

- Set `task.sh ping T12 --in <likely>` as your checkpoint.
- A helper you started IS doing the task: leave it `doing`. `block` it only when nobody is working on it (CI, a person, a busy slot), so the clock stops; `start` it again when you go on.
- Before you stop for the night or a usage limit, `block` it too: an idle clock counts as work.
- At the checkpoint, run `estimate` again with what is LEFT; it prints the minutes used.
- At the cap, stop. Take a cheaper next step, or name the real blocker. Do not retry what failed or start a second agent on the same job.

## After

- `task.sh done T12 --proof <link> --tokens 62k`. Minutes come from the clock. Sat idle, or ran several tasks at once? Give the real ones: `--active 18m`. It also corrects a done task: `task.sh done T12 --active 18m`.
- Tokens: use the total in a helper's result. Do not know it? Leave it out, never guess.
- `task.sh calib` shows how good the estimates were. "actual = 1.5x likely" means: multiply your next likely figure by 1.5. About 20% over is right: more, raise the conservative end; none, you are padding.
