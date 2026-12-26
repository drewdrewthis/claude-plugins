# Nightly review of /how-do-i promises

Goal: every promise ends with what really happened, and the library gets better for it. Run by hand; nothing here is scheduled.

The scripts are in `../../../scripts/`, seen from this file.

1. Look first. This writes nothing:

   ```bash
   bash <scripts>/how-do-i-review.sh --dry-run
   ```

2. Read two or three verdicts against their quote. If they hold up, run it again without `--dry-run`. It closes promises with the quote as proof. The model is asked again, so a verdict can differ.
3. Work through **To fix**: patch each procedure with `/evolve-procedure`, using the reason given. A "Not checked yet" mark comes off by itself when the review confirms a use that worked; do not remove it by hand.
4. Work through **Still missing**: `how-do-i-fill.sh <id>` sends helpers again; or write it yourself with `/update-records procedure` when you know the answer.
5. Look at `promises.sh summary`. A record that failed more than it worked goes first. One used often without failing is a candidate to become a script.
6. Report: how many were reviewed, what was fixed, what was written, what is still open and why.

A promise with no proof is noted as unclear, stays open and is not judged again until its agent closes it. Do not close it by guessing.
