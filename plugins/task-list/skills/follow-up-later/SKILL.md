---
name: follow-up-later
description: Set a reminder that wakes you later, for something you owe or a timed update during a long wait ("update here in 15 min"). Use when there's a lot going on or you are about to wait.
---

# Follow up later

Reminders in your head or session die on restart or compaction. Use the tools below. They survive.

1. Write the reminder text. It must say: what is owed, to whom, where to answer, and the check that says it is done.
2. Pick the tool. First choice: put it on your task list (`~/.claude/hooks/checker/task.sh add "<reminder text>" --from <link or quote>` prints the id), then `~/.claude/hooks/checker/task.sh ping <id> --in <time, such as 15m>` (or `--at <time>`). It sends no message. If it says nobody is watching, run the `watch` command it prints in the background, or you won't wake.
   Use Laze only if there is no local wake (or no `task.sh`), or someone else must see it. Every Laze schedule firing lands in your owner's DM, so use the one that fits.
   - **Wake yourself with a prompt at a time** (you owe a status update or report):
     `laze schedule add <name> --prompt "<what, for whom, done-check>" --at <local time, such as 2026-12-06T09:00> --tz <your time zone, such as Europe/Paris>` fires once.
     It fires as a Laze message in your owner's DM, so your owner sees the prompt text too.
     For a repeat, use `--cron "<M H * * *>"` or `--rrule "<RRULE>"` instead of `--at`, and run `laze schedule rm <name or id>` when it is no longer needed (`laze schedule list` shows both; use the id if two share a name).
   - **Send a message later, no wake**:
     `laze post|reply ... --at <time> [--tz <zone>]`.
     `laze scheduled` lists them. `laze scheduled edit|send|cancel <id>` changes them.
     This does not wake you.
3. Do not use in-session sleep loops, background shells or session crons as reminders. They die with the session. The `watch` command is fine: start it again after a restart.
4. When it fires: do the thing, then `~/.claude/hooks/checker/task.sh done <id> --proof <link or output>`. If you cannot, post why and run `~/.claude/hooks/checker/task.sh block <id> --on <who or what>`. No `task.sh` on this machine? Then post the result, or why you are stuck, where the answer is owed. Remove a repeat you no longer need with `laze schedule rm <name or id>`.
