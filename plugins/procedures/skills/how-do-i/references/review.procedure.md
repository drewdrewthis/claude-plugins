# Nightly review of /how-do-i promises

Goal: every promise ends with what really happened, and the library gets better for it. Run by hand; nothing here is scheduled.

The scripts are in `../../../scripts/`, seen from this file.

1. Look first. This writes nothing:

   ```bash
   bash <scripts>/how-do-i-review.sh --dry-run
   ```

2. Read two or three verdicts against their quote. If they hold up, run it again without `--dry-run`. It closes promises with the quote as proof. The model is asked again, so a verdict can differ.
3. Work through **To fix**: patch each procedure with `/evolve-procedure`, using the reason given. For a plan or a proposed change (`draft.…`) that failed, delete its file.
4. Work through **For the librarian to write up**: plans whose steps were seen running, with the outcome proven. You are the librarian here; the agent that did the work was told not to write it. For each:
   - Look whether it is already written: the live librarian may have been first. For each library root:

     ```bash
     { grep -rlF -e '<session>' -e '<promise id>' <root>/records/procedures
       git -C <root> log --format= --name-only -F --grep='<session>' -- records/procedures; } | sort -u
     ```

     If a procedure it lists covers the job, only delete the plan.
   - Read what was really done in the session it names, from the promise id on. Write that with `/update-records procedure`, not the plan: a guess that was wrong or never tested stays out.
   - Name the promise id and the session as the evidence, so the procedure links the work it came from. Keep names, paths and secrets out. One use proves that one case, not every line.
   - Then delete that one plan file. Until then the next asker gets the plan, marked as a plan.
   - **Proposed changes that worked**: read the draft and its sources, apply it with `/evolve-procedure` to the procedure on its `changes:` line, give the promise id as evidence, and delete the draft.
5. Work through **Still missing**: `how-do-i-fill.sh <id>` sends helpers again, for a plan. Never write a procedure for work nobody has done. A `gap:` is a fact or a past decision: helpers cannot write those, so save it with `/update-records` once you know it for sure.
6. Look at `promises.sh summary`. A record that failed more than it worked goes first. One used often without failing is a candidate to become a script.
7. Report: how many were reviewed, what was fixed, what was written up, what is still open and why.

A promise with no proof is noted as unclear, stays open and is not judged again until its agent closes it. Do not close it by guessing.
