---
name: propose
description: >-
  Turn an idea into a proposal a busy person can say yes or no to: goal, a few ways compared, the best one shown with an example, what is wrong with it, one question. Use whenever you are about to suggest something new to a person: an idea, a design, a plan, a list of rules, a change to how things work, a "we could" or "shall I build". Use it too when they think out loud about something new with you, or say "propose", "how would you do this" or "use the proposal skill". Not for choosing between options that are already on the table (use /decide), a fact, or an order that is already clear.
---

# Propose

A good proposal is mostly thinking the person never sees. They get the result, small enough to answer from a phone. If you send your first idea, they have to find the holes for you.

## Think first, before you write to them

**Size it first.**
- **Small** (you can undo it, under an hour of work): a quick look, one other way, no critic, three or four lines.
- **They think out loud:** say in two lines what you take the goal to be and which way you lean, and ask one question. If they ask "how would you do this?" or "what do you propose?", they want the full proposal.
- **Anything else:** all four steps.

1. **Goal.** What should be better afterwards, and for whom? Write it in one sentence. If you can't, ask that one question and stop.
2. **Look.** What did they already say about this, in their own words? What do we have already, and what happened the last time? Ask /how-do-i, search the chats, count in the real logs. When it is new to us, look outside too: how do others do it, and what did they find? Your memory is not a source: every item in the proposal comes from something you opened.
3. **Compare.** Find two or three ways that really differ. One of them is the smallest thing that could work, or doing nothing. Drop a way that works against the goal. If only one way makes sense, say so and why.
4. **Attack your favourite.** Where does it break, what does it cost, what would make you regret it? Fix it, or pick another way. Then look up this pick by name: did they rule it out before? You looked for the topic in step 2, not for the way you ended up with.
   - **Big one** (many people or agents get it, it is hard to undo, or it takes more than a day): give the goal, the facts and the proposal to one fresh agent on a different model, and ask only for holes. Then answer each hole: change the proposal, or say why it holds. A critic nobody answers is worth nothing. No other model? Use a fresh agent on yours. No agent at all? Say "no second opinion" in the message.
   - No committee. Several agents that each defend a side, with nobody answering anyone, give you more text and not a better idea.

## Then write it

Everything they need to say yes or no, nothing else. Follow the person's length limit; without one, stay under 120 words.

- **Goal:** one line.
- **I propose:** the best way, in one or two lines.
- **Example:** one real case, before and after, or a picture when it is something to look at. People judge an example faster than a description.
- **Why this one:** name the other way and why it lost, in one line: "Not X, because …". Without it they can't tell whether you compared anything, and they will ask.
- **Biggest hole:** the worst thing that is still true about it, and what it costs. After a critic: what you changed because of them.
- **Left out:** what they might expect and won't get.
- **One question** they can answer with one word.

Give each fact and number a link or a file path they can open; "the log" is not enough. Links don't count toward the length. Write "not checked" where you did not check. Too long? Drop extra facts. Never drop "Not X, because …" or the biggest hole.

Before you send it, read their message once more. Each worry and question in it needs an answer in yours. A good idea that skips the thing they were worried about loses to a plainer one that answers it.

## Then wait

For what you proposed, build and start nothing before their yes. Read-only checks to get your facts are fine. A yes you already have still counts: don't ask again. And this is no reason to ask about small things: a call you can make and undo yourself goes through /decide, then you act and report.

If they add or change something, go back to the step it touches, usually Look or Compare, and send the new version with what changed. The full plan comes after the yes.

## Example

Too early:

> We could add a rule checker. It would check 8 rules: secrets, ready without tests, … Shall I build it?

The eight rules came from memory, there is no goal, no other way and no hole. The person had to ask: "did you do the research?"

Better (numbers and paths are made up; yours must be real and open):

> **Goal:** agents stop breaking the rules you repeat most.
> **I propose:** check only the 3 rules broken most. A script checks 2, a model 1.
> **Example:** "PR is ready" while a test is red: the script sees the red test and sends the agent back.
> **Why this one:** checking every rule flagged half of all turns (`logs/checker-run.md`). Doing nothing leaves about 40 breaks a day (`logs/breaks-per-day.csv`).
> **Biggest hole:** rules outside the 3 still get broken unseen.
> **Left out:** style and tone.
> Shall I test it on 10 old turns?
