# claude-plugins

Drü's Claude Code plugin marketplace. Versioned home for the machinery shared
across the personal fleet AND the AppleTree tenant base — one source, two
consumers, no copy drift. **Machinery only:** the knowledge files the agent
generates live outside the plugins, under `~/.claude/records/**` (canonical;
`~/.claude/references/**` is the legacy per-root fallback until a root is
renamed) per the
design record.

## Install

```
/plugin marketplace add drewdrewthis/claude-plugins
/plugin install procedures@drewdrewthis
/plugin install worklog@drewdrewthis
/plugin install delegation@drewdrewthis
/plugin install about-my-person@drewdrewthis
/plugin install take-note@drewdrewthis
/plugin install recall@drewdrewthis
/plugin install heartbeats@drewdrewthis
/plugin install ship@drewdrewthis
/plugin install decide@drewdrewthis
```

## Plugins

### procedures (0.3.0)

The procedural-knowledge system, gates included (gate hooks vendored from
orchard-codex `develop-sweatshop`):

| piece | what |
|---|---|
| `/how-do-i` | the way in to everything the library knows: how to do something, a fact, a past decision. One plain question. Runs the two-stage pipeline (`scripts/how-do-i.sh`): a fast model picks records from a numbered index over every store (`build-record-index.sh`), `compile-records.sh` assembles their full text, a strong model answers from that text alone, with verbatim commands, traps, record ids and what is missing. When a procedure is missing or outdated, helpers (at most two at once, no hook, no service) look in our own work and on the web and save a plan for that one job, or a proposed change to the outdated procedure, in `how-do-i-drafts/` in the state dir, never in the library. The next asker sees a plan marked as proven by nobody, or with how it last went, who says so and why. The librarian writes the procedure, after the work was done. A fact nobody wrote down starts no helpers: the asker saves it with `/update-records`. Every question is an open promise in an append-only `how-do-i.jsonl` in the state dir (mode 0600, obvious secrets cut out); the asker closes it with proof. `scripts/promises.sh list / close / summary` reads it without a model. `scripts/how-do-i-review.sh [--dry-run]` checks open, failed and "worked" promises against the transcript and lists plans that worked for the librarian to write up, with promise id and session; it is run by hand, nothing schedules it |
| `/update-records` | THE single entry point for every knowledge artifact — there is no separate create command. Script-backed via `scripts/log-record.sh`: mistake / decision / solution / failure-mode. Written by hand from `skills/update-records/templates/`: procedure, evolution, and the four rule shapes — principle, invariant, policy, standard. Written by following the longhand procedures in `skills/update-records/references/`: procedure, reference, skill. A new procedure is written only by the librarian after the work was done, or when a person directly asks. Carries the test for choosing among the rule kinds |
| record stores | ten, one per GRC artifact class: `failure-modes` (risk register), `decisions` (governance choices), `solutions` (control patterns), `procedures` (control implementations), `research` (evidence), `plans` (roadmap), `principles` (judgment rules), `invariants` (absolute constraints), `policies` (standing authority), `standards` (control objectives). Defined once in `scripts/lib/stores.sh`; `build-record-index.sh` discovers them at runtime, never by enumerating them in prose |
| `/adherence-check` | cold-read review of an adherence-check report by the `work-reviewer` agent — self-invoked whenever you want a second, skeptical pass before calling work done; not a gate obligation. Findings only; record evolution is the evolve-sweep hook's job, not the review's |
| `/evolve-procedure` | patch an EXISTING procedure from a correction, incident, or friction — deviation, missing step, or stale/broken ref; procedures only, every material patch appends a dated line to that procedure dir's `EVOLUTION.md` |
| `how-do-i-gate` (PreToolUse) | OFF by default (`enable_how_do_i_gate`) — `nudge` (below) reminds instead. Armed, it blocks tool calls until `Skill(procedures:how-do-i)` has run this turn; fail-open, blind fail-opens recorded |
| `am-i-done-gate` (Stop) | OFF by default (`enable_am_i_done_gate`) — `nudge` (below) reminds instead. Armed, it requires one `Skill(procedures:adherence-check)` review on any turn that called tools; asks at most once |
| `nudge` (UserPromptSubmit) | ON by default (`enable_nudge`) — one reminder line per turn that `/how-do-i` and `/adherence-check` exist, then up to 5 related records as `id — description` from `scripts/record-hints.sh`: a keyword match of the prompt against record frontmatter (id, keywords, description) across the stores `lib/stores.sh` discovers, rarer shared words weighted higher, at least two shared words per record, no model call. The lookup runs under a 1 s `timeout` (`RECORD_HINTS_TIMEOUT`); a slow, failed or empty lookup adds nothing; `RECORD_HINTS_MAX` / `RECORD_HINTS_MIN_TERMS` tune it. Main-session turns only, silent for subagents; suppressing it is still recorded like any other switch flip |
| `worklog-record` (Stop, `worklog` plugin) | appends one JSONL line per turn telling the turn's story — what was asked, what came of it, what went wrong: the mechanical half (`session`, `ask_uuid`, `end_uuid`) read from the transcript, and three judged arrays `requests[]`, `outcomes[]`, `mistakes[]` from a cheap model. Every entry is `{text, quote, uuid}` (`mistakes` carries `uuids[]`, needing the offense AND the correction): `text` is the model's summary, capped at 100 characters; `quote` is the evidence it rests on, capped at 120, stored as a run SLICED OUT of the cited candidate's body — located by the model's string, never copied from it. The model may only COPY uuids from a candidate list, and an entry whose quote does not appear in the body of the line it cites is DROPPED WHOLE, never stored quote-less. The caps are a readability bound, not a measured one. **Secrets are redacted** before anything reaches the model or the file (issue #172), within the known limits stated below: every candidate body is redacted before the model sees it and before it is cut, and the model's `text` values get the same pass. Built-in named rules (private keys, `sk-`/`sk-ant`/`sk-lw` keys, GitHub, Slack, AWS, Google and Stripe tokens, and `npm-token`, `gitlab-pat`, `huggingface-token`, `sendgrid-key`, `slack-webhook`, `1password-token`, `jwt`, `digitalocean-token`, `pypi-token`, `shopify-token`, `linear-key`, `vault-token`, `doppler-token`, `atlassian-token`, `grafana-token`, plus a `generic-secret` rule) always run; a match becomes `<redacted:NAME>`. The built-in pass repeats until the text stops changing, so a token that matches only once the token glued before it is a marker is also redacted (a Shopify token directly followed by an `npm_` token); text still changing on the 8th step (a changing pass, a key id run replacement or a tail sweep) becomes one `<redacted:glued-secrets>` marker; the rules-only stage that feeds gitleaks and the full built-ins stage each have this cap. Once the rules settle, 8 or more value characters directly after a marker also become `<redacted:glued-secrets>`. gitleaks scans the output of the rules alone; the key id run and tail steps then run on its result. **Known limits, accepted (issue https://github.com/drewdrewthis/claude-plugins/issues/219):** (1) A tail shorter than 8 characters directly after a marker stays raw, because a lower threshold would remove ordinary text after a marker. (2) **A letter, digit or underscore glued directly in front of a start-guarded token makes the start guard skip it, so the whole usable token stays in the worklog** unless a rule without a start guard also matches it or, for every start-guarded rule except the AWS key id, that character ends a JSON escape, which that guard counts as a start (for an AWS key id, only an uppercase letter or digit does this, also when it ends a JSON escape); with gitleaks present this still holds for some shapes (an npm-shaped token directly after `x` or `FOO_`, an AWS key id directly after `A`), while gitleaks does find others (a Shopify token after `x`); it is accepted because the guard keeps ordinary identifiers such as `npm_config_registry` whole and because the shape is rare, and the differential fuzz test (`plugins/worklog/hooks/tests/redact_diff_fuzz.py`) compares each change with the version on main before the change. (3) **gitleaks-only tokens (Pulumi and others) can stay raw in a few positions.** gitleaks is called with `--ignore-gitleaks-allow`, so a gitleaks allow comment in the scanned text does not hide a finding. In the same single gitleaks run the hook also scans 4 copies of the text with a space in front of punctuation and of every non-ASCII character, so a token that only gitleaks finds is also found when punctuation directly follows it (period, comma, closing bracket, colon, `&`, `#`, `@`, `/`, `?`, `!`, `*`, `%`, `~`, a no-break space, a curly quote). Measured on gitleaks 8.30.1 with one generated fake per rule (146 rules that only gitleaks finds, 16 following characters): 15 rules stay raw or partly raw in one or more cells (89 of 2336 cells); the tables are in https://github.com/drewdrewthis/claude-plugins/issues/238. The rules still raw or partly raw: `aws-amazon-bedrock-api-key-long-lived`, `azure-ad-client-secret`, `cloudflare-origin-ca-key`, `curl-auth-user`, `dropbox-short-lived-api-token`, `flyio-access-token`, `jwt`, `lob-pub-api-key`, `mapbox-api-token`, `rubygems-api-token`, `sidekiq-secret`, `telegram-bot-api-token`, `twitter-bearer-token`, `vault-service-token`, `yandex-access-token`; `rubygems-api-token` and `twitter-bearer-token` can be redacted in part. **What remains: a gitleaks-only token directly followed by `-`, `=`, `+` or `_` stays raw; so does one with a word character glued in front (limit 2); the rules above; texts beyond the copy budget (the copy budget, `_COPY_BUDGET` in `plugins/worklog/hooks/lib/redact.py`, in bytes of original text per batch; the smallest texts get the copies first; a text that does not fit gets the flag only); and with no gitleaks on PATH only the built-ins run. The copies make the one gitleaks run larger (the copies add 4 to 5 times the bytes of the covered texts: about 0.5 MB for one text at the budget, up to about 0.9 MB for a batch of very many tiny texts, because the joining newlines are not counted), so a batch that is close to the gitleaks time limit without them can pass it with them; the row is then stored unjudged (`gitleaks-failed`), never unredacted.** The `known limit:` tests in `plugins/worklog/hooks/tests/worklog-record.bats` pin a sample of these (for example `known limit: a pulumi token stays raw when a word character is glued in front or a hyphen, equals sign, plus sign or underscore follows it`). A token that a built-in rule finds is still redacted. (4) A body goes through two stages (rules only, then full built-ins), each with its own 8-step cap, while a quote goes through the built-ins once. So for a long chain of glued tokens (seen at about 545 to 585 characters) the body can settle token by token where the same text as a quote reaches the cap and becomes one `<redacted:glued-secrets>` marker; the quote is then either not found in the body, and the entry is dropped, or it matches the body only as that bare marker. In the hook a redacted body is also cut to 200 characters, so a quote of a chain this long is dropped with or without this difference. In limit (4) no raw text is stored in any of these cases (it fails closed), so it is accepted. The sweep also removes ordinary text glued directly after a marker, and an all-uppercase word of 20 or more characters starting with `AKIA` or `ASIA` is redacted as a key id. `generic-secret` replaces the keyword AND its value (`token=abc…` → `<redacted:generic-secret>`) on purpose, since over-redacting a worklog row is cheap and a leaked key is not. If `gitleaks` (uses `gitleaks stdin`; on Linux the hook asks gitleaks for its report on `/dev/stdout`: minimum version 8.19.1, tested with 8.19.1, 8.19.2, 8.19.3, 8.20.0, 8.21.0, 8.21.1, 8.21.2, 8.22.0 and 8.30.1, and a `/dev/stdout` that is absent or a regular file gives `gitleaks-failed`; on other systems (macOS) the report path is `-`: minimum version 8.22.0, tested with 8.30.1; the hook reads `gitleaks version` first, and with a gitleaks older than 8.22.0, or a version that cannot be read, gitleaks is not run: only the built-in rules redact, the row is stored unjudged, and the fail-open log gets `gitleaks-failed` for the turn and `gitleaks-too-old` once per session (`gitleaks-too-old` means: upgrade gitleaks to 8.22.0 or later); 8.19.0 and older cannot run `gitleaks stdin` and give `gitleaks-failed` on every system; if gitleaks creates or changes a file named `-` in the working directory of the session during a run, the file can hold a raw report, the hook removes nothing, and `gitleaks-report-file` is noted: delete the file and rotate what it holds; worklog releases without the fix for https://github.com/drewdrewthis/claude-plugins/issues/245, run with gitleaks 8.19.1 to 8.21.2, may have left files named `-` that hold raw secrets in the working directories of sessions; the hook does not search for or delete them; to find them, run `find ~ -xdev -type f -name '-' -exec grep -l -e '"RuleID"' {} +` (prints paths only), and in each repository `git log --all --diff-filter=A --name-only --format= -- ':(glob)**/-'` finds one that was committed at any depth; rotate any secret found) is on PATH it adds its default rules, one batch over the rules' output per call. If gitleaks is absent, only the built-ins run (a narrower list than gitleaks' rule set) and `gitleaks-absent` is noted once per session in `gate-failopen.jsonl` — not a failure, and not every turn, which would swamp the fail-open rate; a `quote` is redacted by the built-ins only and then must match the redacted body, so a quote that holds a gitleaks-only secret is dropped as invented when gitleaks redacted that secret in the body. **Where the body keeps the secret raw (gitleaks is absent, or one of the known limits above applies), the quote matches the body and the raw secret is stored.** Redaction failures are recorded in `gate-failopen.jsonl` under `worklog-record`: `gitleaks-failed` (gitleaks was on PATH but errored, returned bad JSON or timed out, in either pass — the row is still written but UNJUDGED, with empty `requests`/`outcomes`/`mistakes`, so a gitleaks-only secret cannot reach it; if the candidate pass failed the model call is skipped entirely; noted once per turn, in place of `judgment-unavailable`), `gitleaks-too-old` (on a non-Linux system gitleaks is older than 8.22.0 or its version cannot be read, so gitleaks was not run; if the version cannot be read, check the gitleaks install, else upgrade to 8.22.0 or later; noted once per session, with `gitleaks-failed`), `gitleaks-report-file` (gitleaks created or changed a file named `-` in the working directory of the session during the run; it can hold a raw report; the hook removes nothing; noted once per session, with `gitleaks-failed`), `lib-unreadable:redact` (`lib/redact.py` cannot be imported — no model call, no row) and `redact-failed` (redaction died at runtime — no row). Never blocks and never emits a `decision`; runs detached so it cannot serialize a finishing worker. One row per turn, keyed on `ask_uuid`, because `am-i-done-gate` blocking the first Stop and releasing the next makes two Stop fires per turn the normal path. Both fires DETACH, so they overlap: the second starts while the first is still inside its judgment call and has written nothing. A store scan alone would therefore miss and duplicate, so the turn is claimed atomically with `mkdir` before the model call (`WORKLOG_CLAIM_TTL_SECS`, default settle + model timeout + 2 × `WORKLOG_GITLEAKS_TIMEOUT` + 60s, after which a marker left by a killed fire is stealable — so a crash costs at most that turn's row, never a permanent hole). Store `WORKLOG_JSONL` (default `$HOME/.claude/worklog/<project-slug>.jsonl` — deliberately NOT under `~/.claude/projects/`, which other tools glob for session files); `WORKLOG_SETTLE_SECS` (default 3, the transcript tail lags Stop), `WORKLOG_WINDOW` (candidate records offered to the model, default 60), `WORKLOG_MODEL` (default `claude-haiku-4-5-20251001`), `WORKLOG_MODEL_TIMEOUT` (default 120s), `WORKLOG_DEDUP_SCAN` (rows scanned for the dedup key, default 500), `WORKLOG_CLAIM_TTL_SECS` (above), `WORKLOG_GITLEAKS_TIMEOUT` (ceiling per gitleaks batch, default 15s; rejects `0`), `WORKLOG_SYNC=1` (run inline instead of detached, for tests — note it also hides the concurrency the claim exists for, so it is not the shape to test ordering in), `WORKLOG_DISABLE` (any non-empty value = off; also the child's re-entrancy guard). A non-numeric value on any count falls back to its default rather than erroring. `WORKLOG_WINDOW`, `WORKLOG_MODEL_TIMEOUT`, `WORKLOG_DEDUP_SCAN` and `WORKLOG_CLAIM_TTL_SECS` also reject `0` — for `WORKLOG_DEDUP_SCAN` that is a correctness boundary, because `tail -n 0` succeeds silently and a zero scan would switch the one-row-per-turn dedup off, and for `WORKLOG_CLAIM_TTL_SECS` because a zero TTL makes every claim instantly stealable, which is the race with an extra step. `WORKLOG_SETTLE_SECS` accepts `0` deliberately, so tests can skip the settle wait |
| `evolve-sweep` (Stop, async) | after each tool-using turn, one cheap-model triage over the final assistant message decides whether the turn looks evolvable; when it does, wakes the session once (`asyncRewake`) to dispatch `procedure-evolver`, which reviews the full turn transcript and updates records itself. Detector only — never writes a record, never stages a file; silent-degrades on triage failure (no failopen spam); no `stop_hook_active` guard so gate-blocked turns are still swept; off-switch `enable_evolve_sweep` |
| `turn-state-reset` (UserPromptSubmit) / `turn-state-record` (PostToolUse:Skill) | the turn-boundary state the gates read (`$TURN_STATE_DIR`, default `/tmp/claude-turn-state`) |
| `enforce-frontmatter` (PostToolUse:Write\|Edit) | every record .md written under a store beneath `$KNOWLEDGE_ROOT` (default `~/.claude`) must carry the six-key frontmatter (id, kind, date, keywords, links, status) — vendored `lint-frontmatter.sh`, exit-2 feedback on violation; off-switch `enable_frontmatter_check` |
| EVOLUTION.md convention | every procedure dir carries an `EVOLUTION.md` log (`evolution.template.md` in `skills/update-records/templates/`) — one dated line per material change, newest first; `/update-records` explains it |

The machinery is vendored from orchard-codex `develop-sweatshop` (skills,
the `work-reviewer` agent, gate hooks + lib, the two-stage
retrieval pipeline — `how-do-i.sh`, `build-record-index.sh`,
`compile-records.sh` — plus `log-record.sh`, linter, templates) with deliberate
adaptation, marked `PLUGIN ADAPTATION` in the source where it touches code:

- **Data-root defaults:** every script's record-store root defaults to
  `~/.claude` (the host codex) instead of the script's own parent dir —
  upstream the scripts live inside the codex repo; installed as a plugin
  they must not write records into the plugin dir. Override with
  `CODEX_ROOT` (or the per-script vars: `QUERY_RECORDS_ROOT`,
  `MISTAKES_JSONL`, `DECISIONS_DIR`, `SOLUTIONS_DIR`, `FAILURE_MODES_DIR`,
  `LINT_FRONTMATTER_ROOT`, `TURN_STATE_DIR`,
  `KNOWLEDGE_ROOT` for the frontmatter hook).
- **Knowledge home layout:** `${KNOWLEDGE_HOME:-$HOME/.knowledge}` is the
  optional multi-repo root — `modules/<name>/` (one git clone per knowledge
  store), an optional `config.json` (`modules`: ordered list of module
  names/absolute paths, overrides auto-discovery; `state_dir`: override), and
  `state/` (librarian cursors/lock/grooming-queue plus the how-do-i index
  cache). `scripts/lib/stores.sh` resolves store roots as `$CODEX_STORE_ROOTS`
  env > settings.json `.env.CODEX_STORE_ROOTS` > `~/.knowledge/config.json`
  `modules` > auto-discovered `~/.knowledge/modules/*` (git repos, sorted) >
  `$CODEX_ROOT` > `~/.claude`; state dir as `$PROCEDURES_STATE_DIR` >
  config.json `state_dir` > `~/.knowledge/state` (when that dir exists) > the
  XDG state-dir fallback. A one-time migration in `hooks/librarian-poke.sh`
  moves legacy librarian cursors/queue (`~/.claude/librarian/`) and the legacy
  how-do-i index cache (`~/.cache/how-do-i-index/`) into `state/`; module
  clones are never auto-moved.
- **Script paths in skill/agent bodies:** the skills and agents reference the
  plugin-shipped scripts via `${CLAUDE_PLUGIN_ROOT}` / `${CLAUDE_SKILL_DIR}`
  (substituted by Claude Code in skill and agent markdown) instead of
  upstream's repo-relative paths, which would resolve against the caller's
  cwd.
- **Fork-skill model pin:** a `context: fork` skill inherits the PARENT
  SESSION's model, not the `model:` its `agent:` declares — the agent-side
  value is only honoured on the `Agent(subagent_type:)` path. So
  `skills/adherence-check/SKILL.md` re-declares `model:` in its own frontmatter, and
  `hooks/tests/gate-skill-model.bats` holds it in agreement with the agent it
  forks. `recall/skills/recall/SKILL.md` pins one for the same reason, with no
  `agent:` to hold it against. Measured on
  this fork path: an opus-parent session's fork moved to `claude-haiku-4-5`
  when the skill declared `model: haiku`, while the parent's own turns stayed
  on opus — the pin binds the fork without touching the caller. Upstream has no
  equivalent because the gate does not run as a forked skill there.

  **This is documented harness design, not a bug — do not refile it.** The
  Claude Code docs state it outright: the fork-vs-named-subagent table in
  [sub-agents](https://code.claude.com/docs/en/sub-agents) gives a fork's
  model as "same as main session" against a named subagent's "from the
  subagent's `model` field", and the
  [skills](https://code.claude.com/docs/en/skills) frontmatter reference says
  that with `context: fork`, a SKILL's `model:` "sets the forked subagent's
  model instead". The skill-level pin is therefore the only control surface on
  this path, and re-declaring it per fork skill is the intended usage rather
  than a workaround. `hooks/tests/gate-skill-model.bats` sweeps every agent
  declaring `model:` across every plugin and requires the fork skill that
  dispatches it to pin the same tier.

- **No upstream counterpart (the retrieval pipeline is sourced here):**
  orchard-codex#268 removed its query machinery from the codex, and this
  plugin's own `query-records.sh` matcher was dropped in favour of the
  two-stage index pipeline (`how-do-i.sh`, both stages' prompts inlined in
  the script rather than dispatched as agents — see its own header — plus
  `build-record-index.sh` and `compile-records.sh`) — all plugin-local,
  nothing upstream to stay byte-close to.

- **No upstream counterpart (post-turn evolution detector):** `hooks/evolve-sweep.sh`
  and its `enable_evolve_sweep` switch are new machinery, not vendored — a port of
  the Hermes post-turn background-review pattern (detect evolvable material each
  turn, wake once, let the dispatched agent write). The hook is a DETECTOR: it
  never writes a record and never stages a file; judgment and every write belong
  to `agents/procedure-evolver.md`, which it reaches by waking the session.
  Its silent-degrade posture (token/curl/parse failures exit 0 with no record)
  is a deliberate third release class documented in `docs/adrs/001`. Tunable:
  `EVOLVE_SWEEP_MODEL` (default `claude-haiku-4-5`). Requires
  `$HOME/.claude/.credentials.json` (claudeAiOauth token) — tokenless installs
  degrade to inert on every turn.

- **Owner-directed behavioral divergence (issue #130):** evolution dispatch was
  removed from `skills/adherence-check/SKILL.md` (then `skills/am-i-done/`)
  and `agents/work-reviewer.md` — both otherwise byte-close vendored files —
  and `query-shape-guard.sh` now denies Agent for BOTH forks. Dated markers at
  each removal site are load-bearing: without them a `develop-sweatshop`
  re-sync resurrects a dispatch contract the guard denies.

- **Owner-directed alias removal (dec.2026-11-26-agent-system-revamp-steps-3-6):**
  the old `am-i-done` skill, a pure forwarder to `adherence-check`, is
  deleted, and `hooks/turn-state-record.sh` no longer marks its name. The gate
  and state names (`am-i-done-gate`, the `am_i_done` marker) keep the old
  words: they are machinery, not skill names. A re-sync must not restore it.
- **`/how-do-i` is a skill of its own, and `what-do-i-know` is removed** (no
  upstream counterpart, owner-directed): one skill answers how-to questions,
  facts and past decisions. A re-sync must not restore `what-do-i-know` or its
  `goal | terms` call form. It is the ask / fill / close loop in
  `scripts/how-do-i-ask.sh`,
  `how-do-i-fill.sh`, `how-do-i-review.sh`, `promises.sh` and their `lib/`
  files. A run of it satisfies `how-do-i-gate`. `commit-records.sh` no longer
  renames a procedure's `PROCEDURE.md` / `EVOLUTION.md` to its id.

- **Owner-directed behavioral divergence (new procedures):**
  `/update-records` (with `create-procedure.procedure.md`) and
  `/evolve-procedure` let only the librarian write a new procedure, after the
  work was done, or anyone when a person directly asks. A re-sync must not
  restore "no procedure found" as a reason to write one.

- **Owner-directed behavioral divergence (community skills):**
  `skills/update-records/references/create-skill.procedure.md` forbids installing
  or fetching outside community skills (skills.sh and the like); they are
  reference only. A re-sync must not restore the install advice.

- **No upstream counterpart (record hints):** `scripts/record-hints.sh` and the
  hint lines `hooks/nudge.sh` prints after its reminder.

- **Turn worklog:** the `worklog` plugin's `hooks/worklog-record.sh` records one line per turn (shape
  and tunables in the table above) so a later pass can see what happened
  without trawling raw transcripts. "One line per turn" is enforced against
  CONCURRENT writers, not merely repeated ones: `am-i-done-gate` blocking the
  first Stop and releasing the next makes two fires per turn normal, both
  detach, and the second reaches the store while the first is still inside a
  judgment call that has appended nothing. So a `mkdir`-atomic claim keyed on
  `ask_uuid` decides which fire owns the turn before either pays for a model
  call, and the store scan stays as the durable record behind it. Three further
  constraints are not preferences. A `quote` is never stored as the model typed
  it: the model's string only LOCATES the body of the candidate line it cites,
  and the matching run is then sliced out of that body and stored — in the
  whitespace-collapsed form the slicer already gave the bodies. An entry whose
  quote locates nothing is DROPPED WHOLE rather than stored quote-less, because
  a claim wearing the shape of evidence is worse than no claim; and the quote is
  matched against the body of the line the entry POINTS AT, not against the
  candidate blob, so a real sentence attributed to the wrong line fails too.
  Every other pointer in the row is likewise the transcript's own text rather
  than the model's retyping of it. It
  never writes `$HOME/.claude/mistakes.jsonl`: rows there are promoted into
  `records/failure-modes/` (or `references/failure-modes/`, the legacy
  fallback) and thence into the `@`-imported
  `common-mistakes.md`, where one bad row becomes a fleet-wide rule, so
  `mistakes` here is deliberately inert — an entry or none, no severity, no
  category, no failure-mode name, each of those being a corpus-relative
  judgment this hook has no standing to make. And the worklog does not live
  beside the
  session transcript: `~/.claude/projects/` is globbed for `*.jsonl` by
  consumers that treat what they find as session data, so a file rewritten
  every turn in that directory is swept into corpus and, where a consumer
  takes the newest match, mistaken for the transcript itself.
  Dependencies are `jq` and `python3` (the per-entry slice and the mtime read
  need the interpreter; a missing `jq` is itself a recorded fail-open). The
  judgment call is time-boxed by whichever of `timeout`, `gtimeout`, or `perl`
  is present — so a stock macOS with no GNU coreutils still bounds it via
  `perl` rather than, as an earlier cut did, dropping the whole call under a
  missing `timeout`; if none of the three exists the call runs uncapped and
  logs a `no-timeout` note rather than silently skipping.

- **Fork-path agent prompt:** a `context: fork` skill takes its `agent:` as
  identity only — the agent file's prompt body and its `tools:` allowlist are
  NOT loaded into the fork. The
  [skills](https://code.claude.com/docs/en/skills) fork table gives a forked
  skill's Task as "SKILL.md content" against a system prompt "from agent
  type". So `adherence-check`'s review
  contract — what to read, the verdict shape, the sole-review-surface
  Boundaries — lives in `skills/adherence-check/SKILL.md`, the file that actually
  binds; `agents/work-reviewer.md` governs only a direct
  `Agent(subagent_type:)` spawn. Same class as the model pin above: the fork
  path reads the SKILL, never the agent. There is no confirmed skill-level tool
  restriction for forks — `disallowed-tools` is declared on the skill as a
  best-effort second layer, but the docs do not say it reaches a fork, so the
  prose prohibition is the control.

- **Plugin-scoped skill names in gate messages:** the gates' deny/block text
  names `Skill(procedures:how-do-i)` / `Skill(procedures:adherence-check)`,
  the forms that resolve when shipped in a plugin. `hooks/turn-state-record.sh`
  accepts the bare and the scoped form alike, so either satisfies a gate. When the named
  skill file is not readable beside the hooks (`../skills/<name>/SKILL.md`) the
  gate releases instead of denying, recorded as `why:"skill-unresolvable"`.

- **Configuration surface:** `hooks/lib/gate-escape.sh` and the `userConfig`
  block in `.claude-plugin/plugin.json` have no upstream counterpart. In a
  checkout you change a gate's behavior by editing it; installed as a plugin
  you cannot, and the only alternative is uninstalling the whole plugin. Six
  booleans, read by their own hook alone, each recorded to `gate-escape.jsonl`
  on any explicit flip away from its default:

  - **Default OFF** (soft — `nudge` reminds instead of enforcing):
    `enable_how_do_i_gate`, `enable_am_i_done_gate`, `enable_query_shape_guard`.
    Explicitly setting one `true` arms it, recorded as `armed_by`.
  - **Default ON:** `enable_frontmatter_check`, `enable_evolve_sweep`,
    `enable_nudge`. Explicitly setting one `false` releases it, recorded as
    `released_by`.

  Both directions share one `ge_enabled` function and one log; only the
  per-key default differs, so a hook's own `ge_enabled "$KEY"` call site never
  changes when a key's default polarity does.

  Two channels, and **only one of them is trusted**. The userConfig option
  (`CLAUDE_PLUGIN_OPTION_ENABLE_*`) resolves from user/managed settings only
  from Claude Code v2.1.207, so a cloned repo's `.claude/settings.json` cannot
  set it — a floor nothing here enforces, so an older CLI loses even that. The
  plain `PROCEDURES_ENABLE_*` var is **untrusted ambient config**: a project's
  own settings `env` block reaches hook subprocesses on every version, as do
  `.envrc`, a Makefile, or a wrapper launcher. It exists because a userConfig
  option has no per-invocation override, not because it is safe. If you need
  the anti-clone property, set the option and do not rely on the env var.

Host-neutral wording in place of codex-internal file/hook references is a
further, prose-only adaptation class and is not individually marked.

To verify a checkout end-to-end, arm the gates (`enable_how_do_i_gate` /
`enable_am_i_done_gate`, off by default) and run the cycle under
`claude --plugin-dir`: `tool_input.skill` must arrive as the bare skill name,
the reset hook stamp the turn, the record hook mark `how_do_i` / `am_i_done`,
and the `adherence-check` fork dispatch the plugin's own `work-reviewer`.

### Tests

The bats suites for everything shipped here (gates + libs + fail-open,
linter, the retrieval pipeline) live under `plugins/procedures/hooks/tests/`.
Run:

```
cd plugins/procedures && bats hooks/tests
```

### delegation (0.1.0)

Pick the right specialist, brief it properly, and mint a new one when none
fits. **The machinery ships; the roster is the host's** — this plugin carries
the ROUTER and the RULE FOR MAKING agents, never agent files themselves, so
one plugin serves a fleet whose rosters differ.

| piece | what |
|---|---|
| `/delegate` | classify the task shape (kind / difficulty / focus), run `scripts/route-delegation.sh` for the agent + model + why, prefer a domain agent from `lenses.md` when one fits, then build the briefing — self-contained, result-demanding, coding/docs standards woven in — and verify what comes back |
| `/improve` | take an idea, plan, PR or file and return a BETTER version: gather the artifact plus, when it concerns a long-running agent, that agent's `CLAUDE.md`, notes and memory, and past lessons via `/procedures:how-do-i` (hence the `procedures` dependency); run the matching lenses from `lenses.md` in parallel (always a stress-test and a simplicity lens); synthesize the improved artifact, a change list (change, lens, why), rejected suggestions and owner-only questions. Never pushes or edits; a lens whose agent is missing on this host runs as its questions through the built-in `Plan` agent |
| `/help-me` | for an agent that is stuck after its own tries: it hands over two fields, `goal` and `what was tried already`, with no theory. One fresh agent looks up the known way, lists every other way, tries the untried ones with cheap parallel helpers on copies (each way once, 5 at a time, 15 at most), checks the winner itself and saves it via `/procedures:update-records`; if nothing works it returns every way it found, with the exact error of each one it ran. The helping agent's steps are in `plugins/delegation/skills/help-me/references/helping-agent.procedure.md` |
| `lenses.md` | the domain-lens registry shared by `/improve` and `/delegate`: one section per lens with triggers, agent (or `none`) and 3–5 questions. Add a lens by copying a section |
| `/create-new-sub-agent` | mint the specialist the router had no row for: `templates/agent.template.md` (single mandate, right-sized tier, tools allowlist, tripwires) + `references/write-agent-doc.procedure.md`, written into the host roster |
| `scripts/route-delegation.sh` | the routing table AS A SCRIPT — one row per task shape, each agent's model read LIVE from the roster's `model:` frontmatter, so retuning the roster propagates without editing prose. `--list` dumps every route |
| `hooks/guard-general-purpose.sh` | PreToolUse (`Agent\|Task`) hook: denies the `general-purpose` subagent (or an omitted `subagent_type`), which inherits the session model tier, and points at `/delegate` and `route-delegation.sh --list`. Deny, not ask, so unattended sessions never stall; fails open |
| `hooks/improve-nudge.sh` | UserPromptSubmit hook: when a prompt pairs a plan/proposal/design/spec/PR word with an act-on-it word (implement, ship, merge, go ahead, ...) or holds a GitHub PR URL, prints one line suggesting `/delegation:improve`. A cheap regex, not a model call, so no turn is held; silent otherwise and when the prompt already names `/improve`; off with `DELEGATION_IMPROVE_NUDGE=0`; fails open |
| `scripts/lint-agent-files.sh` | structural lint for agent files: frontmatter + `Role` + `Boundaries`, no dates, no issue refs (hard); size budget and missing `model:` (warn) |

Config: `CLAUDE_AGENTS_DIR` for the roster, else `$CODEX_ROOT/agents`, else
`~/.claude/agents`; `LINT_AGENT_FILES_ROOT` (else `$CODEX_ROOT`, else
`~/.claude`) for the linter — the same data-root chaining as `procedures`.

Router exit codes: `0` matched, `1` usage error, `2` no specialist fits **or
this host has no roster at all**, `3` roster drift. That second exit-2 case is
the deliberate **agent-less degradation**: a fresh tenant that has minted no
agents gets the self-extension rule ("mint one via `/create-new-sub-agent`"),
not a drift error about a corruption that does not exist. A matched agent
missing while *other* agents exist is still exit 3 — real drift.

Vendored from the codex, with these adaptation classes marked
`PLUGIN ADAPTATION`:

- **Data-root defaults:** as in `procedures`.
- **Host-neutral wording:** in place of codex-internal file/hook references.
- **Guard hook:** no pinned `PATH`, no hardcoded roster, no bash 4+ syntax.

(No fork-skill model pin here — this plugin ships no `context: fork` skill.)
Tests:

```
cd plugins/delegation && bats hooks/tests scripts/tests
```

### about-my-person (0.1.0)

`/about-my-person` — maintains the ONE whole-readable file about who your
person is (Identity / Preferences / Standing context / dated Changelog):
read whole, replace stale facts, never append blind, no secrets ever.
Lives in a directory alongside `EVOLUTION.md` (dated one-line log of
material profile changes, newest first). Config: `ABOUT_MY_PERSON_DIR`
(default `~/.claude/about-my-person`) or `ABOUT_MY_PERSON_FILE` to override
the file path directly.

### take-note (0.1.0)

Shared work notes for every agent on the machine: `/take-note` (one file per
day) + a capped SessionStart loader (path, open items, yesterday's uncarried open
items, 20 newest entries of today's or the previous day's note). Config: `NOTES_DIR` (default
`~/agent-resources/notes`).

### recall (0.1.0)

`/recall <topic>` — searches what **you and Claude** said in past Claude Code
sessions and synthesizes it into the current one (what it is, what was decided,
where it stands, what's open). Runs in a fork, so reading transcripts never
lands in the main context. Ships the indexer it depends on: `scripts/session-index.py` (an
incremental SQLite FTS5 index over the session transcripts) plus a `SessionEnd`
hook that keeps it warm — the skill also rebuilds on invocation, so the hook is
a latency optimisation, not a correctness requirement.

Scope worth knowing before installing:

- It indexes the **prose of both sides** — your prompts and Claude's replies —
  but not tool calls or their output, so anything Claude only ever wrote into a
  file or a command is not searchable.
- It indexes **every project on the machine** into one store, so `/recall` can
  surface content from unrelated repos or clients. There is no scoping flag.
- Top-level sessions only; subagent transcripts are excluded.

Requires `python3` and a `sqlite3` built with the **FTS5** extension (the default
on most platforms; Alpine's stock sqlite and some conda builds lack it — recall
reports this rather than failing obscurely).

Config: `CLAUDE_CONFIG_DIR` (default `~/.claude`), or `SESSION_INDEX_DB` /
`SESSION_INDEX_PROJECTS` to override either path directly. The index lives at
`~/.claude/sessions.db`; to remove it, `rm ~/.claude/sessions.db*`.

Started from the codex's `scripts/session-index.py` + `hooks/index-sessions.sh`,
but unlike the other plugins this is **a fork, not a vendoring** — the data-root
adaptation is marked `PLUGIN ADAPTATION` as elsewhere, and beyond that the
indexer was substantially rewritten (schema versioning, incremental durability,
provenance from the recorded `cwd`, concurrency-safe open). Do not treat it as
tracking upstream.

`scripts/fts5_query.py` is a separate unit with its own table-driven tests: the
translation of a human's words into an FTS5 MATCH expression has repeatedly
shipped same-class defects, each a *valid* expression that matched the wrong
documents. It has a pure `str -> str` contract; it opens a private in-memory
SQLite connection to ask the tokenizer whether a token indexes to anything, but
touches no on-disk database, filesystem, or environment. Do not reimplement it
in the indexer.

Tests:

```
cd plugins/recall && bats scripts/tests hooks/tests
```

### heartbeats (0.1.0)

`/heartbeats` — the crontab as generated output. One markdown unit file per
recurring job (`name`, `cron`, `command`, `log`, `enabled`, plus a required
`suspension_reason` + `restore_condition` when disabled); the script renders
them into a single marker-delimited block and can `render`, `diff`,
`drift-check`, or `install` it.

Guarantees:

- **Only the managed block is ever rewritten.** Lines outside the markers come
  back byte for byte, CR bytes and all — absent a concurrent writer, since cron
  exposes no lock and read-modify-write over a crontab is inherently racy. The
  one normalisation is that a crontab whose last line lacks a newline gets one
  on the next install that actually writes. Note that some cron builds
  (Debian-family) prepend their own generated preamble to `crontab -l` output;
  those lines are outside the managed block, so they are faithfully written
  back and can accumulate across installs through no fault of this tool.
- **No auto-install.** `install` without `--approve` is a dry run that exits 2
  having written nothing. It renders the block and diffs it against the live
  managed region — that much it has to do to show you anything — and stops
  there: the spliced crontab body is not computed until the approval gate has
  been passed, so there is no dry-run path that builds one.
- **It fails closed, loudly.** One unreadable unit renders nothing rather than
  a partial block; a crontab with unpaired or duplicated markers is an error on
  every operation rather than a "no block yet"; a `crontab -l` that fails for
  any reason other than "no crontab for this user" is an error rather than an
  empty crontab. Each of those defaults would end with a crontab containing the
  managed block and nothing else.
- **Suspended jobs stay visible**, rendered as a commented line carrying the
  reason and the restore condition, rather than vanishing from the file.

Requires `python3` (stdlib only). Config: `HEARTBEATS_UNITS_DIR`, else
`CODEX_ROOT` (default `~/.claude`) giving `<root>/heartbeats/units`.
`HEARTBEATS_CRONTAB_FILE` substitutes a plain file for the real crontab and
exists so the tests never touch one.

Tests:

```bash
cd plugins/heartbeats && bats scripts/tests
```

### ship (0.1.0)

`/ship:ship` (bare `/ship` also resolves while nothing else claims the name) —
the one delivery flow for shipping code. Four modes the skill routes between:
**LAUNCH** (spin up a worker for an issue), **IMPLEMENT** (do the work, delegate
every edit), **REVIEW/QA** (review + capture use-proof), **PR+MONITOR** (open the
PR, arm a watcher, drive to merged). A `/tmp/claude-ship-flow-$CLAUDE_SESSION_ID`
flag tracks the phase.

Prose-only skill — no scripts or hooks of its own, so no bats suite. Vendored
from `orchard-codex@develop-sweatshop` (`skills/ship`); own-file references
rewritten to `${CLAUDE_PLUGIN_ROOT}`. On a re-sync, keep what
`references/monitor.md` marks `PLUGIN ADAPTATION` (owner-directed, #186).

**Host dependencies not shipped by this plugin** (present on an orchard-codex
checkout; absent on a box whose `~/.claude` is not one, e.g. drew-sweatshop —
the skill's prose loads and reads, but these do not run until installed
separately):

- Scripts: `~/.claude/scripts/session-truth`, `scripts/verify-ci-shard-tally.sh`,
  `~/.claude/tooling/orchardist-watch/pr.sh` (the skill names a REST fallback for
  boxes without it), `records/procedures/github/scripts/tag.sh`.
- Readiness check, from the https://github.com/drewdrewthis/langwatch-sweatshop toolkit
  (not orchard-codex): `~/Projects/langwatch-sweatshop/modules/github/scripts/pr-ready-check.sh`
  and its `lib/gh-checks-rest.sh`. The skill calls it by that path.
- Config: `~/.claude/fleet.env`.
- Knowledge records: the `~/.knowledge/modules/shared/records/**` deep-dive
  procedures/principles (launch, orchestrate, delegation-routing, browser-qa,
  drive-pr, pr-ready-check, review-methodology, ci-green-before-ready) — cited,
  not required for the happy path.
- Agents from the host roster: `ac-reviewer`, `coder`, `proof-reviewer`.

### decide (0.1.0)

`/decide:decide` (bare `/decide` also resolves) — resolve a decision yourself
instead of deferring it to the human. Triage (fast / lite / full), decompose
each undesirable consequence (severity×probability, reversibility, floor test),
run the autonomy gate, act, and write an auditable decision record. Escalates
only the genuinely irreversible, ruin-class, or values-laden minority.

| piece | what |
|---|---|
| `hooks/decision-ask-guard.sh` | PreToolUse (`mcp__plugin_discord_discord__reply`, Discord reply tool only) hook: denies a Discord reply that asks the owner to decide when any item is not marked one-way-door or values-laden with a recommendation, and points at `/decide:decide`. Deny, not ask, so unattended sessions never stall; fails open (bad JSON, no `jq`, no `python3`) |

`/decide:propose` — turn an idea into a proposal a person can say yes or no to:
think first (goal, what is known, a few ways compared, attack the favourite, one
critic on another model for a big one), then a short message with an example, the
way that lost, the biggest hole and one question. Nothing is built before the yes.
Use `/decide` for a call you can make and undo yourself.

The `/decide` skill is vendored from `orchard-codex@develop-sweatshop` (`skills/decide`,
including its `EVOLUTION.md`); the hook is covered by a bats suite:

```
cd plugins/decide && bats hooks/tests
```

**Host dependencies not shipped by this plugin:**

- Decision-record store: `~/.knowledge/modules/shared/records/decisions/`
  (the host data root — a record store, deliberately never inside the plugin).
- Discovery: the `procedures` plugin's `/how-do-i`.
  `scripts/query-records.sh` is referenced for keyword discovery and is not
  shipped here.
- Referenced `~/.knowledge/modules/shared/records/**` principles/solutions and
  the `decide-whitepaper.md` methodology doc.
- The `decision-ask-guard` hook needs `jq` and `python3` on `PATH`; without
  them it fails open (allows the reply, one stderr line).

## docs/

`docs/adrs/001-procedural-knowledge-system.md` — the design rationale behind
the procedures plugin, consolidated into one record: the
procedure/skill/hook taxonomy, the per-turn invariant gates, records and
discovery, and the evolution loop.

`docs/principles/` — the binding coding/delegation/docs/clean-up standards,
vendored from the codex. `.claude/agents/` carries the codex reviewer agents
(principles, hygiene, security, test) for working in this repo. See
[CONTRIBUTING.md](CONTRIBUTING.md).
