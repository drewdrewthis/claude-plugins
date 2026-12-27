# Nightly review of /how-do-i promises

Goal: every promise ends with what really happened, and the library gets better for it. Run by hand; nothing here is scheduled.

The scripts are in `../../../scripts/`, seen from this file.

1. Look first. This writes nothing:

   ```bash
   bash <scripts>/how-do-i-review.sh --dry-run
   ```

2. Read two or three verdicts against their quote. If they hold up, run it again without `--dry-run`. It closes promises with the quote as proof. The model is asked again, so a verdict can differ.
3. Work through **To fix**: patch each procedure with `/evolve-procedure`, using the reason given. For a draft (`draft.…`) that failed, correct its file or delete it.
4. Work through **Ready to move into the library**: drafts that a later question was answered from, with their steps seen running and the outcome proven. Nobody else moves them. For each:
   - Read the whole draft and its sources. Is it safe, right, and free of names, paths and secrets? One use proves that one case, not every line.
   - A new procedure: write it with `/update-records procedure`. A change (its file has a `changes:` line): apply it with `/evolve-procedure` to the procedure it names. Leave the "Not checked yet" line out, and give the promise id as evidence.
   - Then delete that one draft file. Until then the next asker gets the draft, still marked.
5. Work through **Still missing**: `how-do-i-fill.sh <id>` sends helpers again; or write it yourself with `/update-records procedure` when you know the answer. A `gap:` is a fact or a past decision: helpers cannot write those, so save it with `/update-records` once you know it for sure.
6. Look at `promises.sh summary`. A record that failed more than it worked goes first. One used often without failing is a candidate to become a script.
7. Report: how many were reviewed, what was fixed, what was moved, what was written, what is still open and why.

A promise with no proof is noted as unclear, stays open and is not judged again until its agent closes it. Do not close it by guessing.
