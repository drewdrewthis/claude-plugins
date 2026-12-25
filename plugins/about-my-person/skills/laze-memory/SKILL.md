---
name: laze-memory
description: How to save, correct, check and clear lines in your Laze memory. Use when you are about to save, change or remove a Laze memory line, tell your person what they once said or decided, or act on a line whose source you have not opened this session, and when a line clashes with a newer message or the live system. Not for messages no line touches, tasks (/task-list) or work notes (/take-note).
user-invocable: true
---

# Laze memory

A line says what was true when it was written. It tells you where to look; it is not proof.

**Save it?** Yes, if a later session would go wrong without it: an order, a decision, a correction, a trap you hit. An idea or a question from your person is not an order.
- Orders, and how you do your job: `--layer agent`. Person memory loads only when that person started the turn.
- Facts about your person: no `--layer`. Facts of one chat: `--layer notes`, which everyone in that chat reads.
- Tasks and what is only true today: the task list. What the whole company needs: `laze wiki`. Secrets: never.

**Write it.** One fact per line, with who, date and source (message id or link). Keep their exact words in quotes when the meaning matters:
`laze memory note --layer agent --said "Sam, 3 Mar, message 4821: \"one printer at a time, switch when it is empty\""`
- `--said` their words, `--decided` a decision made, `--verified` you checked it (say how).
- `--inferred` you worked it out yourself. It stays inferred until you check it.
- Refused? `--said` needs their words in double quotes. `agent_turn_ambiguous` means: add `--channel <id of this chat>`.

**Check it** before you act on it or quote it. Open the source and read it, once per session. Then quote the source, not your summary. If there is no source or it won't open, say so and treat the line as inferred.
An agent once shortened "one account at a time, switch at 100%" to "a rotation". It then told its person their own rule wrongly, because it never opened the message.

**New order against an old line:** `laze memory correct <N> --said "<new line>"`, with the old line's `--layer`. Never add a second line beside it. "Just this once" changes nothing in memory.

**Clear** as you save: `laze memory remove <N>` (same `--layer`) for lines that are over, doubled or contradicted. Look up the numbers again with `laze memory wake` before each removal.
Keep about 30 lines; more did not help in our test. Never drop an order that still holds to make room.

**Line and reality disagree?**
- A fact: the newer message or the live system wins. Correct the line.
- An order: only newer words from your person change it. If the system does something else, tell them; don't rewrite the order.

**Where memory ends.** For a new goal, even a vague one, memory is not enough. Search the records (/what-do-i-know), then make one plan (/plan) and have it stress-tested (/improve).
