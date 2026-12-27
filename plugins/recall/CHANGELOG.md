# Changelog

## [0.5.0](https://github.com/drewdrewthis/claude-plugins/compare/recall-v0.4.1...recall-v0.5.0) (2026-12-27)


### ⚠ BREAKING CHANGES

* **procedures:** /what-do-i-know is gone. Ask /how-do-i one plain question instead of "goal | terms".

### Features

* **procedures:** /how-do-i replaces /what-do-i-know: one plain question, a second answer, and a promise to close ([#303](https://github.com/drewdrewthis/claude-plugins/issues/303)) ([6215a43](https://github.com/drewdrewthis/claude-plugins/commit/6215a43d133c010313ca075149ccbd5bc0c37b77))

## [0.4.1](https://github.com/drewdrewthis/claude-plugins/compare/recall-v0.4.0...recall-v0.4.1) (2026-12-25)


### Bug Fixes

* **recall:** accounts that link to one index share one build lock ([#295](https://github.com/drewdrewthis/claude-plugins/issues/295)) ([f022b0b](https://github.com/drewdrewthis/claude-plugins/commit/f022b0b08d89719494fb8891eb9d9d1baca061b4))
* **recall:** run one index build at a time, at lowest priority ([#286](https://github.com/drewdrewthis/claude-plugins/issues/286)) ([394eb6f](https://github.com/drewdrewthis/claude-plugins/commit/394eb6f30eeab0dd462d29dbd168552515964430))

## [0.4.0](https://github.com/drewdrewthis/claude-plugins/compare/recall-v0.3.1...recall-v0.4.0) (2026-11-26)


### Features

* **procedures,delegation:** /improve, record hints and /improve nudge; drop am-i-done/how-do-i aliases ([#280](https://github.com/drewdrewthis/claude-plugins/issues/280)) ([6a0e85f](https://github.com/drewdrewthis/claude-plugins/commit/6a0e85feea90f73dce1d99336dae5520025d182c))

## [0.3.1](https://github.com/drewdrewthis/claude-plugins/compare/recall-v0.3.0...recall-v0.3.1) (2026-11-18)


### Bug Fixes

* **recall:** replace lone surrogates so one cut emoji cannot abort the build ([#274](https://github.com/drewdrewthis/claude-plugins/issues/274)) ([f3d3336](https://github.com/drewdrewthis/claude-plugins/commit/f3d333611fd24a726a5e8fbbb7258f7908cd2497))

## [0.3.0](https://github.com/drewdrewthis/claude-plugins/compare/recall-v0.2.0...recall-v0.3.0) (2026-11-18)


### Features

* **recall:** extract the FTS5 query translator as a pure unit ([#26](https://github.com/drewdrewthis/claude-plugins/issues/26)) ([1f87b43](https://github.com/drewdrewthis/claude-plugins/commit/1f87b435d6e22067aa8238776c5e742f9e044133))
* **recall:** new plugin — /recall over a bundled session index ([#27](https://github.com/drewdrewthis/claude-plugins/issues/27)) ([1f770da](https://github.com/drewdrewthis/claude-plugins/commit/1f770da712b1de86305e57c0da6f73039fd6bd1b))
* **recall:** windowed FTS indexing, project scoping, and index hardening ([#96](https://github.com/drewdrewthis/claude-plugins/issues/96)) ([9e9d33e](https://github.com/drewdrewthis/claude-plugins/commit/9e9d33e956fbbedf922d297bc419923d1ecfe7d1))


### Bug Fixes

* **recall:** index messages delivered mid-turn (queued_command attachments) ([#272](https://github.com/drewdrewthis/claude-plugins/issues/272)) ([e971593](https://github.com/drewdrewthis/claude-plugins/commit/e971593b4b66b81107ba6a9cc077f2480d643ec2))
