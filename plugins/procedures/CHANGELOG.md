# Changelog

## [0.20.0](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.19.0...procedures-v0.20.0) (2026-12-27)


### Features

* **procedures:** /how-do-i answers a gap with a plan, not a procedure ([#311](https://github.com/drewdrewthis/claude-plugins/issues/311)) ([6668e3f](https://github.com/drewdrewthis/claude-plugins/commit/6668e3f6c0da3f4f8f2ea6a4f1df82f75225b79e))

## [0.19.0](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.18.2...procedures-v0.19.0) (2026-12-27)


### ⚠ BREAKING CHANGES

* **procedures:** /what-do-i-know is gone. Ask /how-do-i one plain question instead of "goal | terms".

### Features

* **procedures:** /how-do-i replaces /what-do-i-know: one plain question, a second answer, and a promise to close ([#303](https://github.com/drewdrewthis/claude-plugins/issues/303)) ([6215a43](https://github.com/drewdrewthis/claude-plugins/commit/6215a43d133c010313ca075149ccbd5bc0c37b77))

## [0.18.2](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.18.1...procedures-v0.18.2) (2026-12-25)


### Bug Fixes

* **procedures,delegation:** match Laze prompts on the person's words, not the memory text ([#290](https://github.com/drewdrewthis/claude-plugins/issues/290)) ([52861c2](https://github.com/drewdrewthis/claude-plugins/commit/52861c22aedb7b1eb92ebcc9bb93870a969db058))

## [0.18.1](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.18.0...procedures-v0.18.1) (2026-12-22)


### Bug Fixes

* **procedures:** never install community skills (skills.sh) ([#284](https://github.com/drewdrewthis/claude-plugins/issues/284)) ([9040493](https://github.com/drewdrewthis/claude-plugins/commit/9040493026d0635f9d5f2b68f31751a5dea2818f))

## [0.18.0](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.17.7...procedures-v0.18.0) (2026-11-26)


### Features

* **procedures,delegation:** /improve, record hints and /improve nudge; drop am-i-done/how-do-i aliases ([#280](https://github.com/drewdrewthis/claude-plugins/issues/280)) ([6a0e85f](https://github.com/drewdrewthis/claude-plugins/commit/6a0e85feea90f73dce1d99336dae5520025d182c))


### Bug Fixes

* **procedures:** am-i-done gate exits before the transcript scan when the gate is off ([#269](https://github.com/drewdrewthis/claude-plugins/issues/269)) ([2e6b195](https://github.com/drewdrewthis/claude-plugins/commit/2e6b19553d5b4c0264a544bf56318165bf56f6e6))

## [0.17.7](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.17.6...procedures-v0.17.7) (2026-10-10)


### Bug Fixes

* **procedures:** librarian gate defers at the ceiling and re-checks pressure mid-scan ([#233](https://github.com/drewdrewthis/claude-plugins/issues/233)) ([8296dc4](https://github.com/drewdrewthis/claude-plugins/commit/8296dc4446ff3d039f21b55105e8ed299697827a))

## [0.17.6](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.17.5...procedures-v0.17.6) (2026-10-10)


### Bug Fixes

* **procedures:** how-do-i refuses an index with no record line ([#241](https://github.com/drewdrewthis/claude-plugins/issues/241)) ([6d3405e](https://github.com/drewdrewthis/claude-plugins/commit/6d3405eb3248c95b062e7a96ec9b3f91200b14a8))

## [0.17.5](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.17.4...procedures-v0.17.5) (2026-10-10)


### Bug Fixes

* **procedures:** run the headless librarian with a scoped allowlist, not auto mode ([#199](https://github.com/drewdrewthis/claude-plugins/issues/199)) ([fe9b664](https://github.com/drewdrewthis/claude-plugins/commit/fe9b66472e85e74de665ed0f8d9677f32d392836))
* **worklog,procedures:** keep the worklog judge out of the mistake intake, give mistake rows a session, keep channel quotes whole ([#235](https://github.com/drewdrewthis/claude-plugins/issues/235)) ([d4da805](https://github.com/drewdrewthis/claude-plugins/commit/d4da805be02db3b0038fbd0185c88e120d7ee260))

## [0.17.4](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.17.3...procedures-v0.17.4) (2026-10-10)


### Bug Fixes

* **procedures:** green the red gate and how-do-i suites, run them in CI, fix commit-records on git 2.55 ([#221](https://github.com/drewdrewthis/claude-plugins/issues/221)) ([f7510ef](https://github.com/drewdrewthis/claude-plugins/commit/f7510ef2515f0bec4707eb5f1f8910b9e8f13196))
* **procedures:** librarian hook advances cursors, cools down wakes, commits mistakes.jsonl ([#191](https://github.com/drewdrewthis/claude-plugins/issues/191)) ([ee0040a](https://github.com/drewdrewthis/claude-plugins/commit/ee0040a02f1f76a32edfe57c0e95cbf872f04bd3))
* **procedures:** make how-do-i stage 1 session-free so the index cannot be lost ([#229](https://github.com/drewdrewthis/claude-plugins/issues/229)) ([76c6e9f](https://github.com/drewdrewthis/claude-plugins/commit/76c6e9fb646d276606a1001cf7b8769bc0a1dd4c))


### Tests

* **procedures:** arm both gates in gate-failopen.bats ([#209](https://github.com/drewdrewthis/claude-plugins/issues/209)) ([c271738](https://github.com/drewdrewthis/claude-plugins/commit/c2717387f46c81eda70ed1365ed841dd59ae8902))
* **procedures:** share the git shim, pin the .index guard with markers, ignore the system gitconfig ([#224](https://github.com/drewdrewthis/claude-plugins/issues/224)) ([9d4377b](https://github.com/drewdrewthis/claude-plugins/commit/9d4377b9df9c7107f24dc587441d3f80d88f7c01))

## [0.17.3](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.17.2...procedures-v0.17.3) (2026-10-06)


### Bug Fixes

* **procedures:** librarian skips its own drain sessions; log batch skips ([#182](https://github.com/drewdrewthis/claude-plugins/issues/182)) ([e907b01](https://github.com/drewdrewthis/claude-plugins/commit/e907b01a46ef1857e0b3ec115bbafb63739a4afa))

## [0.17.2](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.17.1...procedures-v0.17.2) (2026-10-06)


### Bug Fixes

* **procedures:** librarian drains one bounded batch; cursors advance only over issued lines ([#179](https://github.com/drewdrewthis/claude-plugins/issues/179)) ([6ed0f64](https://github.com/drewdrewthis/claude-plugins/commit/6ed0f64ca789b360f638e5dc5a706edc36248968))

## [0.17.1](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.17.0...procedures-v0.17.1) (2026-10-06)


### Bug Fixes

* **procedures:** --paths only accepts .md under the records dir or plans/; spec says --what is inline-only ([fd13a58](https://github.com/drewdrewthis/claude-plugins/commit/fd13a5829f19d2a23a3aab65602c5620ad7b98d8))
* **procedures:** -file metadata flags require a regular file and keep trailing newlines ([c431aec](https://github.com/drewdrewthis/claude-plugins/commit/c431aec4b7298b30ee2f34be032c31dab561209b))
* **procedures:** confine -file metadata to the procedures state dir; align spec and librarian doc ([fbce9f4](https://github.com/drewdrewthis/claude-plugins/commit/fbce9f4423d3339825c79ef42ff9f2c91c1af893))
* **procedures:** file-based metadata flags and symlink rejection in commit gate ([4e27c5a](https://github.com/drewdrewthis/claude-plugins/commit/4e27c5a9f7cda8bdad7c9e912a0a77fa7bd2f284))
* **procedures:** harden librarian commit gate per CodeRabbit round 2 ([2504038](https://github.com/drewdrewthis/claude-plugins/commit/250403836b59a6afe9042dea27413ed2cf6e22cf))
* **procedures:** harden librarian commit gate per CodeRabbit round 2 ([2addaa7](https://github.com/drewdrewthis/claude-plugins/commit/2addaa7da8b34365aafc95e1db868d17563d2fc3))
* **procedures:** let headless librarian drains run and commit ([#178](https://github.com/drewdrewthis/claude-plugins/issues/178)) ([91b25ff](https://github.com/drewdrewthis/claude-plugins/commit/91b25ff266ac06bc0397cd1910b1f8ad1f465a45))


### Tests

* **procedures:** AC19 asserts the index stays empty when a non-record path is rejected ([d3a06d8](https://github.com/drewdrewthis/claude-plugins/commit/d3a06d8388ef482d7e6442aa26a81c62c332f94a))

## [0.17.0](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.16.0...procedures-v0.17.0) (2026-09-07)


### Features

* **procedures:** librarian commit gate — deterministic validate + structured commit (commit-records.sh) ([#168](https://github.com/drewdrewthis/claude-plugins/issues/168)) ([75dc66e](https://github.com/drewdrewthis/claude-plugins/commit/75dc66eb125430610ab6687d944517532c93e247))


### Bug Fixes

* **procedures:** load-gate + ionice the librarian drain so it cannot storm the box ([#165](https://github.com/drewdrewthis/claude-plugins/issues/165)) ([47cd678](https://github.com/drewdrewthis/claude-plugins/commit/47cd6789315d5e60a46e4669aa5703f4e15ef68f))

## [0.16.0](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.15.0...procedures-v0.16.0) (2026-09-04)


### Features

* records/ is the record tree; references/ kept as legacy fallback per root ([#163](https://github.com/drewdrewthis/claude-plugins/issues/163)) ([67814cd](https://github.com/drewdrewthis/claude-plugins/commit/67814cdf43fa4220ba7738eca22b562f7a85f8ed))

## [0.15.0](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.14.1...procedures-v0.15.0) (2026-09-04)


### ⚠ BREAKING CHANGES

* drop ~/.claude fallback root — knowledge must live in ~/.knowledge modules ([#161](https://github.com/drewdrewthis/claude-plugins/issues/161))

### Features

* drop ~/.claude fallback root — knowledge must live in ~/.knowledge modules ([#161](https://github.com/drewdrewthis/claude-plugins/issues/161)) ([7f51912](https://github.com/drewdrewthis/claude-plugins/commit/7f51912a1b4ecab6401bdd65f9e70a6a35c8e84f))

## [0.14.1](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.14.0...procedures-v0.14.1) (2026-09-04)


### Bug Fixes

* require bash 4+ for declare -A scripts, re-exec on macOS 3.2 ([#156](https://github.com/drewdrewthis/claude-plugins/issues/156)) ([7c2a6b8](https://github.com/drewdrewthis/claude-plugins/commit/7c2a6b8480355c2faa8bf2f91ecedc49c27d4015))

## [0.14.0](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.13.3...procedures-v0.14.0) (2026-09-03)


### Features

* **procedures:** ~/.knowledge home — module auto-discovery, config.json, state dir ([#154](https://github.com/drewdrewthis/claude-plugins/issues/154)) ([a0a028e](https://github.com/drewdrewthis/claude-plugins/commit/a0a028e209fb600adc3e61b75ca95db11f729152))

## [0.13.3](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.13.2...procedures-v0.13.3) (2026-09-03)


### Bug Fixes

* **procedures:** settings.json store roots outrank legacy CODEX_ROOT ([#151](https://github.com/drewdrewthis/claude-plugins/issues/151)) ([3f8c059](https://github.com/drewdrewthis/claude-plugins/commit/3f8c059e020055f37e9e13ef5fa0e310ce7f08c6))

## [0.13.2](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.13.1...procedures-v0.13.2) (2026-09-03)


### Bug Fixes

* fall back to settings.json for CODEX_STORE_ROOTS when env unset ([#149](https://github.com/drewdrewthis/claude-plugins/issues/149)) ([5299eb9](https://github.com/drewdrewthis/claude-plugins/commit/5299eb99f5f7af2e2524061584cda6066b077dc3))

## [0.13.1](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.13.0...procedures-v0.13.1) (2026-09-02)


### Bug Fixes

* **procedures:** invalidate the how-do-i index cache on roots/record changes ([#147](https://github.com/drewdrewthis/claude-plugins/issues/147)) ([4bb9bbf](https://github.com/drewdrewthis/claude-plugins/commit/4bb9bbfc5ee0ac37351827ece87b2b2936b30911))

## [0.13.0](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.12.0...procedures-v0.13.0) (2026-09-01)


### ⚠ BREAKING CHANGES

* **procedures:** soft gates by default; what-do-i-know + adherence-check skills ([#144](https://github.com/drewdrewthis/claude-plugins/issues/144))

### Features

* **procedures:** librarian single-writer intake + multi-root index ([#145](https://github.com/drewdrewthis/claude-plugins/issues/145)) ([586be3b](https://github.com/drewdrewthis/claude-plugins/commit/586be3b8e1d4f7687a8ee2c0195759cac56f599e))
* **procedures:** soft gates by default; what-do-i-know + adherence-check skills ([#144](https://github.com/drewdrewthis/claude-plugins/issues/144)) ([82eb2e5](https://github.com/drewdrewthis/claude-plugins/commit/82eb2e558c55b794d6aca88ed495dca686185741))

## [0.12.0](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.11.0...procedures-v0.12.0) (2026-08-28)


### ⚠ BREAKING CHANGES

* **worklog:** procedures no longer ships the worklog-record Stop hook; install the worklog plugin to keep per-turn logging.

### Features

* **worklog:** extract the worklog Stop hook into its own plugin ([#138](https://github.com/drewdrewthis/claude-plugins/issues/138)) ([2c39512](https://github.com/drewdrewthis/claude-plugins/commit/2c395121e6f6228cb83d6cf79f655cc2d1c1003b))


### Bug Fixes

* **procedures:** treat an empty how-do-i selection as an answer, not a failure ([#142](https://github.com/drewdrewthis/claude-plugins/issues/142)) ([0d72b78](https://github.com/drewdrewthis/claude-plugins/commit/0d72b7848d0f10091cb1e7e8bbf6c3f36844cf69))

## [0.11.0](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.10.0...procedures-v0.11.0) (2026-08-27)


### Features

* **procedures:** worklog-record Stop hook — one JSONL line per turn ([#95](https://github.com/drewdrewthis/claude-plugins/issues/95)) ([d7c1342](https://github.com/drewdrewthis/claude-plugins/commit/d7c1342dfe6caae2f8ef8af8fca7b2a59247996a))
* **worklog:** record the turn as requests/outcomes/mistakes with per-entry evidence ([#104](https://github.com/drewdrewthis/claude-plugins/issues/104)) ([1f4ff06](https://github.com/drewdrewthis/claude-plugins/commit/1f4ff069c4f8a1a26e9e498434279109c3f22982))


### Bug Fixes

* **procedures:** run how-do-i inline and remove the orphaned procedure-scout agent ([#135](https://github.com/drewdrewthis/claude-plugins/issues/135)) ([88ea6f3](https://github.com/drewdrewthis/claude-plugins/commit/88ea6f36435ecc3d6e037a3752f55fc93da952e6))
* **procedures:** run how-do-i inline to end the session-budget fork wedge ([#135](https://github.com/drewdrewthis/claude-plugins/issues/135)) ([#137](https://github.com/drewdrewthis/claude-plugins/issues/137)) ([88ea6f3](https://github.com/drewdrewthis/claude-plugins/commit/88ea6f36435ecc3d6e037a3752f55fc93da952e6))

## [0.10.0](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.9.1...procedures-v0.10.0) (2026-08-25)


### ⚠ BREAKING CHANGES

* **procedures:** fire record evolution from an evolve-sweep Stop hook, not from /am-i-done ([#132](https://github.com/drewdrewthis/claude-plugins/issues/132))

### Features

* **procedures:** fire record evolution from an evolve-sweep Stop hook, not from /am-i-done ([#132](https://github.com/drewdrewthis/claude-plugins/issues/132)) ([8b7d3bf](https://github.com/drewdrewthis/claude-plugins/commit/8b7d3bf4495f1f1fd7e81db96b6046e3079207c3))

## [0.9.1](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.9.0...procedures-v0.9.1) (2026-08-24)


### Bug Fixes

* **procedures:** make the orwrap gateway fallback actually take effect ([#126](https://github.com/drewdrewthis/claude-plugins/issues/126)) ([86b57f2](https://github.com/drewdrewthis/claude-plugins/commit/86b57f2c0fd48a3153e7be3577e2aafd5d30dd68))

## [0.9.0](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.8.1...procedures-v0.9.0) (2026-08-24)


### Features

* **procedures:** cut how-do-i over to the index pipeline; drop query-records ([#124](https://github.com/drewdrewthis/claude-plugins/issues/124)) ([6ef760c](https://github.com/drewdrewthis/claude-plugins/commit/6ef760c0d661c84e57cd32174e48191a0987aebe))

## [0.8.1](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.8.0...procedures-v0.8.1) (2026-08-24)


### Bug Fixes

* **procedures:** how-do-i gateway compat + harness token cut ([#122](https://github.com/drewdrewthis/claude-plugins/issues/122)) ([2f85dde](https://github.com/drewdrewthis/claude-plugins/commit/2f85dde1848bc3a68ae5d08cdf6f89dd92300cd8))
* **procedures:** how-do-i works through gateways and cuts harness token cost ([2f85dde](https://github.com/drewdrewthis/claude-plugins/commit/2f85dde1848bc3a68ae5d08cdf6f89dd92300cd8))

## [0.8.0](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.7.1...procedures-v0.8.0) (2026-08-24)


### Features

* **procedures:** indexed two-stage retrieval for how-do-i, description as retrieval surface ([#112](https://github.com/drewdrewthis/claude-plugins/issues/112)) ([217112e](https://github.com/drewdrewthis/claude-plugins/commit/217112e123de9d4305e506860c885a7d3c7d3556))

## [0.7.1](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.7.0...procedures-v0.7.1) (2026-08-20)


### Bug Fixes

* **procedures:** allowlist WebFetch/WebSearch in the how-do-i gate ([25cdbb1](https://github.com/drewdrewthis/claude-plugins/commit/25cdbb15482f471c06c683b244aaee40f0f82ff8))
* **procedures:** allowlist WebFetch/WebSearch in the how-do-i gate ([f35c987](https://github.com/drewdrewthis/claude-plugins/commit/f35c987f73ad34ce49b05d96723034c91f74fc94))
* **procedures:** review fixes — Edit -eq 1 coverage, hook status assert, honest comments ([6d5552c](https://github.com/drewdrewthis/claude-plugins/commit/6d5552c2717d5d41cd562a0658d75b31871d4ce5))

## [0.7.0](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.6.0...procedures-v0.7.0) (2026-08-18)


### Features

* **procedures:** --project filter over the record project: key ([752b798](https://github.com/drewdrewthis/claude-plugins/commit/752b7988fb1e5b2696f71bdb242e39bfb51d176b))
* **procedures:** --project filter over the record project: key ([2f33e5e](https://github.com/drewdrewthis/claude-plugins/commit/2f33e5e667c090aebd95bed0e4a5e787c3e07539))
* **procedures:** one off-switch per gate, on by default, recorded when used ([4c8552a](https://github.com/drewdrewthis/claude-plugins/commit/4c8552a5af8aaf95b1be38be6219c1eb84bf4a3e))
* **procedures:** one off-switch per gate, on by default, recorded when used ([c830914](https://github.com/drewdrewthis/claude-plugins/commit/c830914ca485f433e96a98fbdf8aefe59278296a))
* **procedures:** write and validate the record `project:` field end to end ([6810f9b](https://github.com/drewdrewthis/claude-plugins/commit/6810f9ba1f49be0b057c06d095787a70d042705b))


### Bug Fixes

* address CodeRabbit review — vendor marker + POSIX-portable KEYS extraction ([3ed4119](https://github.com/drewdrewthis/claude-plugins/commit/3ed41199bf310eb4265a4e750e1f8429cc8e105c))
* **procedures:** clarify --recurrence-of governs by pattern's earliest ts ([b0a269f](https://github.com/drewdrewthis/claude-plugins/commit/b0a269fbb75ed2765cd9ca3aa67d20f54b8da11f))
* **procedures:** clarify --recurrence-of governs by pattern's earliest ts ([aa74c18](https://github.com/drewdrewthis/claude-plugins/commit/aa74c18e9e83cd73fe3a99d0eaff55f8c6167f40))
* **procedures:** final review polish — pin the shim, correct the comments ([47372f0](https://github.com/drewdrewthis/claude-plugins/commit/47372f07cc99db1d882c69fdbb103783263feb34))
* **procedures:** make --recurrence-of lookup return the pattern's earliest ts ([8b56a1f](https://github.com/drewdrewthis/claude-plugins/commit/8b56a1f33b00d7dc474f2d7038913b0a9d7d054d))
* **procedures:** review — record releases not invocations, correct the docs ([840e799](https://github.com/drewdrewthis/claude-plugins/commit/840e79914946b40bf372fe8eec8d3924b6cc16b4))
* **procedures:** review round 2 — classify releases correctly in both directions ([7501f6c](https://github.com/drewdrewthis/claude-plugins/commit/7501f6c916cff54f33715141f7067ddb341cfc40))
* **procedures:** say WHY how-do-i re-gates each turn in the deny message ([81f6830](https://github.com/drewdrewthis/claude-plugins/commit/81f6830febd2a0cfb2c81123acc7887f0a939030))


### Documentation

* **procedures:** emit the bare earliest ts, not the whole record ([3fd1e3b](https://github.com/drewdrewthis/claude-plugins/commit/3fd1e3ba1b0cd474492550ea93aa309d8539866e))


### Tests

* **procedures:** give the escape-lib mutation sandbox a skills/ dir ([ff3921a](https://github.com/drewdrewthis/claude-plugins/commit/ff3921ac5aa400e746375c5163f157a68fd689aa))
* **procedures:** pin the deny message's reasoning and the per-turn invariant ([28d926e](https://github.com/drewdrewthis/claude-plugins/commit/28d926e41dd7429a1e09c98cbb0f5fa831550865))

## [0.6.0](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.5.0...procedures-v0.6.0) (2026-08-18)


### Features

* **recall:** new plugin — /recall over a bundled session index ([#27](https://github.com/drewdrewthis/claude-plugins/issues/27)) ([1f770da](https://github.com/drewdrewthis/claude-plugins/commit/1f770da712b1de86305e57c0da6f73039fd6bd1b))


### Bug Fixes

* **procedures:** close how-do-i-gate allowlist holes (Agent bypass, chain guard) ([#59](https://github.com/drewdrewthis/claude-plugins/issues/59)) ([827da27](https://github.com/drewdrewthis/claude-plugins/commit/827da270532c5acf5c620e3a653331162cccf07d))
* **procedures:** restrict how-do-i-gate Agent allow to compliance dispatches ([827da27](https://github.com/drewdrewthis/claude-plugins/commit/827da270532c5acf5c620e3a653331162cccf07d))

## [0.5.0](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.4.1...procedures-v0.5.0) (2026-08-17)


### ⚠ BREAKING CHANGES

* **procedures:** the /log and /create-new slash commands no longer exist. Use /update-records <kind> for every knowledge artifact. Skill discovery is description-driven, so agents resolve the new command without changes; only a human typing the old slug is affected.

### Features

* **procedures:** GRC frame + replace /log and /create-new with /update-records ([#64](https://github.com/drewdrewthis/claude-plugins/issues/64)) ([da9d6f4](https://github.com/drewdrewthis/claude-plugins/commit/da9d6f4589a7123ed39a783db2f6cffb5b62821b))

## [0.4.1](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.4.0...procedures-v0.4.1) (2026-08-14)


### Bug Fixes

* **procedures:** gate messages resolve ([#28](https://github.com/drewdrewthis/claude-plugins/issues/28)), latent SIGPIPE ([#46](https://github.com/drewdrewthis/claude-plugins/issues/46)), scout repo resolution ([#48](https://github.com/drewdrewthis/claude-plugins/issues/48)) ([#50](https://github.com/drewdrewthis/claude-plugins/issues/50)) ([165ea0d](https://github.com/drewdrewthis/claude-plugins/commit/165ea0d54f08ecdcd75b8ba7eaa9bd65b77478ad))

## [0.4.0](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.3.1...procedures-v0.4.0) (2026-08-14)


### Features

* **procedures:** gate how-do-i on mutation + field-anchored mistakes.jsonl recall ([#39](https://github.com/drewdrewthis/claude-plugins/issues/39)) ([2e3b232](https://github.com/drewdrewthis/claude-plugins/commit/2e3b2321a909d6de9183b45b839b54c97817f47d))
* **procedures:** scout retrieval loop — batch fetch, warm digests, tier pin (closes [#34](https://github.com/drewdrewthis/claude-plugins/issues/34), [#24](https://github.com/drewdrewthis/claude-plugins/issues/24), [#22](https://github.com/drewdrewthis/claude-plugins/issues/22)) ([#45](https://github.com/drewdrewthis/claude-plugins/issues/45)) ([79c9af3](https://github.com/drewdrewthis/claude-plugins/commit/79c9af37e05e486e88f6584af18ad1da067d42e3))

## [0.3.1](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.3.0...procedures-v0.3.1) (2026-08-09)


### Bug Fixes

* **procedures:** traverse symlinked store dirs (find -H) ([#36](https://github.com/drewdrewthis/claude-plugins/issues/36)) ([f421166](https://github.com/drewdrewthis/claude-plugins/commit/f421166dd77bc2236de56a11fa8c8467937a810f))

## [0.3.0](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.2.3...procedures-v0.3.0) (2026-08-09)


### Features

* **procedures:** query the titw vendor store; byte-safe scans ([#33](https://github.com/drewdrewthis/claude-plugins/issues/33)) ([1d23fe2](https://github.com/drewdrewthis/claude-plugins/commit/1d23fe2e873d28a6390a713257c57f448392eac7))

## [0.2.3](https://github.com/drewdrewthis/claude-plugins/compare/procedures-v0.2.2...procedures-v0.2.3) (2026-08-07)


### Bug Fixes

* **procedures:** bound the scout's search to the record stores ([#9](https://github.com/drewdrewthis/claude-plugins/issues/9)) ([4cb4071](https://github.com/drewdrewthis/claude-plugins/commit/4cb4071d2f4d507d3eee0d5cc04e72f8f3620150))
* **procedures:** bump to 0.2.2 to ship the gate-fork model pin ([#29](https://github.com/drewdrewthis/claude-plugins/issues/29)) ([6f737d4](https://github.com/drewdrewthis/claude-plugins/commit/6f737d47aebd637d81dc7303733c963670e2de9c))
* **procedures:** make a bad query loud, and bound the scout's toolset ([#23](https://github.com/drewdrewthis/claude-plugins/issues/23)) ([6327b8c](https://github.com/drewdrewthis/claude-plugins/commit/6327b8cbc356f38617b62b02dce31464fc49eab0))
* **procedures:** pin both gate forks to sonnet — a context:fork skill inherits the session model, not its agent's ([#25](https://github.com/drewdrewthis/claude-plugins/issues/25)) ([3bcddd5](https://github.com/drewdrewthis/claude-plugins/commit/3bcddd50a6e29a400573ddc7c1d391a6e65a68be))
* record namespaced skill invocations (gate wedge) ([cab1f2e](https://github.com/drewdrewthis/claude-plugins/commit/cab1f2e32cc2bbf09694f689674e1f2f9050f781))


### Performance

* **procedures:** 50x faster query-records, capped --full dump, scout batch-read flow + CodeRabbit config ([#5](https://github.com/drewdrewthis/claude-plugins/issues/5)) ([1135439](https://github.com/drewdrewthis/claude-plugins/commit/1135439f82338ead97207e6ece522837e99a381a))
