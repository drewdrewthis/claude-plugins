---
name: just-recipes
description: Runs project tasks through named `just` recipes and grows the recipe library. Lists recipes with `just --list` (plus the global library, `just --justfile ~/.claude/just/justfile --list`, when the machine has it) and runs the recipe that covers the task. When none does and the task will repeat, adds a recipe with a one-line doc comment to the project's justfile instead of a one-off script, a /tmp helper or a notes file; the global library changes only through the repo that ships it. Required before any shell command other than plain lookups (ls, cat, cd, pwd, echo, which).
when_to_use: Use when the user asks to run, test, build, deploy, lint or release something in a repo, says "just" or "recipe", or asks to set up a task they will repeat.
---

# just-recipes

## Enforcement model

- A PreToolUse hook acts on raw Bash in every repo. `JUST_RECIPES_ENFORCE`:
  - unset / default = **nudge.** The command runs; `additionalContext` names a matching recipe; when none matches it adds no text and only logs the command.
  - `strict` = **deny.** Every non-allowlisted command is blocked — use a recipe, or the wrap command the hook names (if any).
  - `off` / `0` = silent.
- Passes untouched: `just ...` (every segment of a chain), and the read-only verbs `cd`, `pwd`, `echo`, `ls`, `cat`, `command -v`, `which`. Everything else is raw execution, command substitution (`$(...)`, backticks) included.
- Escape hatch: a `wrap` recipe runs the command under timeout/output-cap guardrails and logs it. When the hook gives advice (a recipe matched, or strict mode), it names the wrap command if a wrap recipe resolves; advice that names none means no usable wrap recipe resolved. No advice says nothing about wrap. The hook names a project recipe `wrap` first, else the `wrap` of the optional global library at `~/.claude/just/justfile`, present only if your machine provides it (`JUST_GLOBAL_JUSTFILE` overrides the path); `wrap-report` also comes from that optional library.
- Advice with no wrap named: in nudge mode the command already ran, so add a recipe for next time. In strict mode, add a recipe to the project justfile and run that; if you cannot, stop and ask the user.
- Optional project wiring, if your machine provides the global library — add to the project justfile to expose its recipes as `global::<recipe>`:

  ```just
  mod global '~/.claude/just/justfile'
  set fallback
  ```

  ⚠ A module recipe such as `global::wrap` runs in the library's directory, not yours, unless it carries `[no-cd]`; the hook never names that form.

## Habit loop

Friction from a denied/wrapped command → write a script → add a recipe calling it, with a doc comment → discoverable via `just --list`. `just wrap-report` (if the optional global library is installed) summarizes wrap.log — treat it as the recipe backlog.

## Flat-recipe convention

One kebab-case recipe per intent, flat namespace. Chooser stubs (e.g. `just log` printing which log-* recipes exist) are cheap — add them freely.

## Steps

1. **Discover before composing.** Run `just --list` in the project (add `--list-submodules` if the justfile mounts modules) before writing any ad hoc shell command. **If the project has no justfile and your machine provides the optional global library, use `just --justfile ~/.claude/just/justfile --list`.** If a listed recipe covers the intent, use it instead of assembling the equivalent shell yourself.
2. **Unfamiliar recipe → inspect first.**
   - `just --show <recipe>` — print its definition without running it.
   - `just --dry-run <recipe>` — print the commands it would run without executing them.
3. **Run it.**
   - `just <recipe> [args...]`
   - Module recipes: `just <module>::<recipe>` (e.g. `just global::deploy`).
4. **Machine-readable introspection**, when you need the full recipe set/structure programmatically:
   - `just --dump --dump-format json`
   - `just --summary`
5. **Global/shared library convention.** A project justfile may mount a shared recipe library via `mod global '<path>'` (the path is per-machine — never hardcode a home directory path) and enable `set fallback` so recipes not found locally resolve from a parent directory's justfile. Expect these when a repo's own `just --list` looks sparse.

## Authoring conventions (when asked to add or edit a recipe)

- Name in lowercase kebab-case with an explicit verb (`build-image`, not `image`).
- Destructive actions must look destructive in the name: `kill-session`, `delete-server`, `drop-db` — never a bare noun or euphemism. This naming is authoring guidance, not a safety check (see Boundaries).
- Keep recipes thin: nontrivial logic goes in a script the recipe calls, not inline in the justfile.
- Add a doc comment line directly above each recipe — `just --list` surfaces it.
- Add the recipe where its owners keep it: the project's justfile, or, for a task across repos, the repo that ships the global library. Never edit the installed global library file directly.
- The know-how goes in the recipe (or the script it calls), not in a one-off shell line, a /tmp helper or a notes file such as `api.md`: `just --list` is how the next agent finds it.

## Boundaries

- Never run any recipe that may mutate or delete data or infrastructure without explicit user instruction for that specific action — judge by what the recipe does, not by whether its name looks destructive; an innocuous name is not a safety signal.
- `--list`, `--show`, `--dry-run`, `--summary`, `--dump` skip recipe bodies, not recipe files: top-level backticks, `shell(...)`, and `dotenv-command` can still evaluate during discovery. Not universally side-effect-free — read the justfile for these before treating discovery commands as inert.
