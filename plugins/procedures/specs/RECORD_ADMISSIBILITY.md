---
id: std.record-admissibility
kind: standard
date: 2026-09-05
keywords: [commit-records, check-sanitization, check-sections, lint-frontmatter, build-record-index, librarian, admissibility, gate, duplicate-id, case-twin, size-cap]
links: { standards: [std.record-frontmatter], principles: [], adrs: [] }
status: active
title: Record Admissibility
description: The deterministic gate every record must clear before a librarian commit lands in a knowledge store.
---

# Record Admissibility

This is the single source of truth for the **deterministic admissibility gate**
run by `scripts/commit-records.sh` before any record is committed into a
knowledge-store repo. The scripts cite this file; they do not re-describe the
rubric. No rule here calls a model or the network — the whole gate is
headless bash.

The gate is about **shape and safety, never truth**. Contradictory records are
allowed. The gate never reconciles meaning; it only rejects records that are
malformed, unsafe to publish, or structurally corrupting to the corpus.

## The pipeline

`commit-records.sh` runs these steps per store root, in order, and **aborts
atomically** (no commit, no push) on the first failure, appending an actionable
note — root, failing path(s), which check rejected them — to the librarian
grooming queue (`<state-dir>/grooming-queue.md`, resolved via
`scripts/lib/stores.sh` `procedures_state_dir`).

1. **Pull** — `git pull --rebase` when an upstream is configured (skipped for a
   local-only repo). Before it, the gate sets `mistakes.jsonl merge=union` in
   the clone's `info/attributes`, so two machines' appends merge instead of
   conflicting.
2. **Clean-up (normalize)** — for each record path: canonical frontmatter key
   order (the seven keys of `std.record-frontmatter`, then any extra keys in
   original order), `links: {}` when empty, trailing whitespace stripped, and
   the filename kebab-slug made to match the `id` (`<prefix>.<slug>` →
   `<slug>.md`; a procedure directory's `PROCEDURE.md` and `EVOLUTION.md` keep
   their names). Idempotent and in place. The slug comes from file content,
   so before any rename it must be one ASCII `[A-Za-z0-9._-]` filename
   component with no `..`, not `.`, not starting with `-` or `.`, not ending
   with `.`, and not naming a file Claude Code auto-loads as instructions
   (`CLAUDE.md`, `CLAUDE.local.md`, `AGENTS.md`, any case), and the target
   must resolve to the record's own directory; otherwise the gate blocks
   (`id-slug`) and the file stays where it is. A `--paths` entry or a staged
   path with one of those basenames, or under a `.claude/` dir, blocks too
   (`memory-file`).
3. **Validate — baseline** (all rejections abort+queue):
   - **Frontmatter** — `lint-frontmatter.sh` (schema keys present, `id` unique
     within the root, `links:` resolve, `keywords:` non-empty).
   - **Sanitization** — `check-sanitization.sh` (no personal home paths, Slack
     tokens, or private-key material). `/home/ubuntu/` is an allowed path.
   - **Sections** — `check-sections.sh` (per-kind required sections). WARN-only
     by default; blocks under `LINT_SECTIONS_REQUIRED=1`.
   - **Frontmatter block present** — a record `.md` whose first line is not
     `---` is **blocked**, never warned.
   - **Duplicate id across the whole root** — after the step-1 rebase, the
     entire record tree (not just the changed paths) is scanned; two records
     sharing an `id:` abort. A staged record that is individually clean but
     collides with one already on the rebased history would make
     `build-record-index.sh` abort fleet-wide on the next pull, so it is caught
     here.
   - **Case-twin paths** — two paths differing only by case (over `git ls-files`
     plus staged paths, compared case-insensitively) abort, so a
     case-insensitive macOS checkout cannot wedge a case-sensitive host.
   - **Size cap** — a record file larger than **32768 bytes** is rejected; a
     file of exactly 32768 bytes passes, 32769 bytes is rejected.
4. **Validate — per-store** — if `<root>/scripts/validate.sh` is executable, it
   is run with the changed record paths as `$@`; a non-zero exit aborts. This is
   how a store adds a rule (e.g. the langwatch `<prefix>.langwatch.<slug>`
   namespace) without a plugin release. Contract: exit `0` = admissible,
   non-zero = block; offending paths to stderr.
5. **Index** — `build-record-index.sh --root <root> --out <root>/.index`; the
   gate — not the caller — stages the rebuilt index, so it lands in the same
   commit as the records it describes.
6. **Structured commit** — the gate stages the record `.md` paths given in
   `--paths` (record paths only; a `.index` entry is tolerated for caller
   compatibility but ignored, since the gate rebuilds and stages `.index`
   itself in step 5) and never `-A`, then makes a commit whose message carries
   the reason (below). The transcript-derived reason fields arrive as: `--what`
   (inline only; the kinds and counts), `--why`/`--source`/`--evidence`
   (inline via `--why`/`--source`/`--evidence` or from a file via
   `--why-file`/`--source-file`/`--evidence-file`, whose path must live under
   the procedures state dir). The inline and `-file` forms of a field are
   mutually exclusive. They land verbatim in the commit body, so they are
   **bounded pointers**: each is capped at 2048 bytes and run through the same
   `check-sanitization.sh` leak classes before the commit, so a personal path,
   token, or key cannot ride into history via a trailer. A new commit every
   drain, never `--amend`, never `--force`.

   **`mistakes.jsonl`** — the root-relative `mistakes.jsonl` is the one non-`.md`
   path `--paths` accepts. It skips steps 2–4. Here it is staged, and only the
   rows the staged blob ADDS vs `HEAD` are vetted with
   `check-sanitization.sh --strict`, which skips a hit only when its whole
   value is a placeholder (`/home/<user>`, `KEY=<your-key>`, `TOKEN=${VAR}`). It is append-only: a removed row, a NUL byte, a
   scanner failure, or an unreadable diff aborts. The one allowed removal is a
   newline-less last row that the first added row starts with; the glued line
   is scanned whole (a token can straddle the join) and only its new tail is
   quarantined, unless the old prefix alone already leaks, when the tail is
   judged alone. A row that leaks moves to
   `<state-dir>/mistakes.quarantine.jsonl` (outside git, mode 600) with a queue
   note (line and leak class only); the clean rows still commit, and the subject
   gets the recounted `<n> mistakes (<k> quarantined)`.
   `commit-records.sh --release-quarantine <root>` puts a root's quarantined
   rows back for review; it refuses while that `mistakes.jsonl` has uncommitted
   changes. The quarantine rewrite and `log-record.sh`'s append share one lock
   (`<git-dir>/mistakes.lock`); the quarantine file has its own
   (`<state-dir>/mistakes.quarantine.lock`). Both files are rewritten through a
   temp file and a rename.

   A call with nothing staged exits 0 with `nothing to commit` and queues
   nothing; one with only a rebuilt `.index` staged commits it as
   `records(<store>): refresh index`.

   <!-- PLUGIN ADAPTATION: no upstream counterpart — documents the plugin-local librarian commit-gate machinery. -->
7. **Push** — `git push`; on rejection, `git pull --rebase` and retry once; if
   that still cannot fast-forward, `git rebase --abort`, leave the tree clean,
   and queue the root+files. Never a force-push.

## Commit message template

```
records(<store-basename>): <what>

why: <why>
source: <source>
evidence: <evidence>
```

## Per-kind required sections (check-sections.sh)

| kind | required sections |
|---|---|
| decision | Goal, Chosen path, Outcome |
| solution | The problem shape, The fix |
| failure-mode | Mistake, Correct |
| procedure | Steps |

A kind not listed has no section requirement. Section presence is a heading
whose text contains the named phrase (case-insensitive).
