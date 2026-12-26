---
name: pr-readiness-check
description: Check whether a PR is ready before telling the user or any human it is. Use before saying a PR is ready.
---

A PR is not ready for the user or any human unless: CI has finished and is fully green, all AC are met, the description is up to date, the reviewers have run and signed off, and it is out of DRAFT.

Run the single source of truth and quote its output:

    bash ~/Projects/langwatch-sweatshop/modules/github/scripts/pr-ready-check.sh <owner> <repo> <pr#>

Procedure: ~/.knowledge/modules/shared/records/procedures/review-qa/pr-ready-check/PROCEDURE.md. If the script is missing or prints `ERROR` (e.g. no GitHub sign-in), don't call the PR ready: ask an agent on a machine that can run it, and quote its output. READY: your own PR may be merged (merge it unless #deploys says merging is closed or the PR is on hold; a colleague's PR is theirs, don't merge it). AWAITING_HUMAN: GitHub still wants an approval; wait for the review bot, and if C11 says a code owner's review is missing, tell the Chief Assistant. MERGED means nothing is left to do. Anything else: say what is missing, fix it, and run it again.
