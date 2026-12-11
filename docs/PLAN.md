# sherpa — readiness plan (v0.1)

Survey date: 2026-12-12. Status: **v0.1 is implemented and verified** — code, tests, CI and a
standalone binary are in place; only publishing the release remains.

> Re-checked on the updated runtime **Lute `1.0.1-nightly.20261210`** (measurement 2026-12-12 02:04).
> The previous revision of this plan was written for Lute `1.0.0`; everything that changed after the
> update is marked “↑ 1.0.1”.

## Stage status

| Stage | Status | Delivered |
| :--- | :--- | :--- |
| P0 hygiene | ✅ | rebuilt `.gitignore`, `.luaurc` with aliases, vendored `batteries` + `NOTICE`, test harness, README/CHANGELOG/LICENSE, CI (Windows + Ubuntu), `.styluaignore` |
| P1 utilities | ✅ | `types`, `errors`, `ui`, `fs_extra`, `jsonx`, `jsonc`, `toml_writer`, `args`, `tools/runner` + tests |
| P2 config/generators | ✅ | `core/{config,context,state}`, generators `luaurc/stylua/rojo/darklua/gitignore/rokit/pesde`, `editors/{editors,vscode}` + tests |
| P3 templates and commands | ✅ | 6 templates, `tools/git`, `commands/{create,sync,doctor,hooks}`, `main.luau` routing |
| P4 pipeline | ✅ | `tools/{rojo,darklua,stylua,luau_lsp,pesde}`, `core/{pipeline,watcher}`, `commands/{build,dev,check,test,ci,pkg}` |
| P5 build | ✅ | `lute compile` → `build/sherpa` (8.5 MB), e2e: `init` → `build` → `check` → `test` → `ci` → `dev` with the watcher |
| Studio acceptance | ✅ | Rojo 7.7.1 (Creator Store) connected to `sherpa dev`, patch accepted, `ReplicatedStorage.Shared` / `ServerScriptService.Server` / `StarterPlayerScripts.Client` created, `greeting.luau` edit arrived live, playtest printed both greetings. Screenshots — [docs/acceptance](acceptance) |
| Release | ⏳ | Q5: publishing binaries — tracked by [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md) |

Technical deviations from the spec found during implementation are recorded in
[DECISIONS.md](DECISIONS.md) (section “v0.1 implementation”). The key ones: renamed `init.luau`
modules, alias-require in templates, generated `rokit.toml`/`pesde.toml`, and `--locked` only when a
lockfile exists.

---

## 1. What the project had at the start

| Artifact | State |
| :--- | :--- |
| `docs/CONCEPT.md` | CLI orchestrator concept, 104 lines |
| `docs/AGENT_SPEC.md` | v0.1 specification, 378 lines: structure, contracts, 5 stages, acceptance criteria |
| `AGENTS.md` | rules: skills → Firecrawl → `lute` (lint) → `stylua` → `darklua` → Rojo |
| `rokit.toml` | pinned toolchain (was git-ignored) |
| `.luaurc` | only `languageMode: strict`, no aliases required by the spec |
| `stylua.toml` | Luau, tabs, 120, LF, AutoPreferDouble |
| `.vscode/settings.json` | pointed at a nonexistent `sharptypes.d.luau` |
| `src/` | **empty** — the spec calls for ~42 files |
| `tests/` | **missing** — 4 tests in the spec |
| Git | one commit, no remote, identity configured |

In short: only documents were ready; everything else was implementation work.

## 2. Environment facts (verified by running, not assumed)

Toolchain matches `rokit.toml`: `rokit 1.2.0`, `lute 1.0.1` (nightly `20261210`; `lute --version`
prints plain `1.0.1`), `stylua 2.6.0`, `darklua 0.19.0`, `luau-lsp 1.70.1`, `rojo 7.7.1`, plus
`pesde 0.7.6`, `git`, `node`. The latest **stable** Lute release is still `v1.0.0`; `1.0.1` exists
only as nightly.

| Check | Result |
| :--- | :--- |
| `lute compile entry.luau` | ✅ single 8.5 MB exe, `@std/*`/`@lute/*` embedded, binary runs |
| `lute check <dir>` | ✅ recursive, `--!strict` (W0), resolves `.luaurc` aliases, exit 1 on error |
| `lute lint <dir>` | ✅ works, supports `--rules <path>`, exit 0 on clean code |
| `lute format --check` | ⚠️ experimental in 1.0.1; does not normalise indentation and complains about files it would not change |
| `lute setup` | ✅ writes typedefs to `~/.lute/typedefs/1.0.1`; `--with-luaurc` adds `std`/`lute` (tilde paths) and `lint`/`transform` |
| `process.onSignal` | ✅ available in 1.0.1: `process.onSignal(signal, cb): SignalHandle`, `SIGINT`/`SIGTERM` guaranteed, `SIGBREAK` on Windows |
| `rojo sourcemap` | ✅ |
| `darklua process` + `convert_require` | ✅ **only** when the sourcemap sits in the project root (see §3.5) |
| `luau-lsp analyze` | ⚠️ defaults to `--platform=roblox`; use `--platform=standard` for lute/lune. `~` in aliases resolves |
| `stylua --check` | ✅ exit 1 on unformatted code |
| `fs.watch` on Windows | ⚠️ **not recursive**: only the watched directory reports events |
| Long-lived watcher | ⚠️ keeps the event loop alive; requires explicit `process.exit(0)` |
| `fs.mkdir` | ⚠️ throws when the directory exists |
| `@batteries/*` | ❌ still unavailable at runtime in 1.0.1 (`@batteries is not a valid alias`) |
| Roblox Studio MCP | ✅ Studio with the Rojo 7.7.1 plugin — acceptance passed |
| Firecrawl MCP `firecrawl_search` | ⚠️ occasionally returns a schema error; `web_search`/`web_fetch`/`firecrawl_developer_search` work |

Conclusion: the runtime covers the implementation. The update fixed the main defect (`process.onSignal`).

## 3. Spec deviations (fixed before coding)

| # | Spec says | Reality | Decision |
| :--- | :--- | :--- | :--- |
| 3.1 | use `@batteries/toml`, `@batteries/cli`, `@batteries/richterm` | absent from the 1.0.1 runtime | **vendor** `batteries/{toml,cli,richterm,deque}` from the Lute repo (MIT) into `vendor/batteries/`, wire the `batteries` alias in `.luaurc` |
| 3.2 | `@std/json`: `parse`/`encode` | API is `deserialize`/`serialize`/`object`/`asObject`/`asArray` | use real names behind `utils/jsonx` |
| 3.3 | `process.onSignal` in `sherpa dev` | ✅ available in 1.0.1 | implement signal-based shutdown as specified |
| 3.4 | `task.cancel` from `@std/task` | not in `@lute/task`, present in `@std/task` | import `@std/task` for debounce/cancel |
| 3.5 | `.sherpa/sourcemap.json` as `rojo_sourcemap` | darklua resolves sourcemap `filePaths` relative to the sourcemap file, so a sourcemap inside `.sherpa/` silently breaks conversion | keep `sourcemap.json` in the project root, `"rojo_sourcemap": "../sourcemap.json"` in configs under `.sherpa/` |
| 3.6 | `luau-lsp analyze --defs=<path>` | flags are `--definitions @NAME=PATH`, `--sourcemap`, `--base-luaurc`, `--ignore`, `--platform` | `--platform=roblox --sourcemap=sourcemap.json --definitions=@roblox=…` for Roblox, `--platform=standard` otherwise |
| 3.7 | `luau-lsp.types.definitionFiles = { … }` | VS Code expects an array | emit an array |
| 3.8 | `sherpa test` runs `lune`/`lute`/`rocale` | no `lute test` command; `@std/test` exists | `tests/run.luau` entry point, `lute run tests/run.luau` |
| 3.9 | `stylua` is the formatter | 1.0.1 adds experimental `lute format` | keep `stylua` only, never wire `lute format` into CI |
| 3.10 | `@lute/syntax` for v0.3 | typedefs exist, runtime module is unavailable outside `lute transform` | revisit in v0.3 |
| 3.11 | one stable Lute runtime | `onSignal` only exists in nightly; `lute setup` writes `~/.lute/typedefs/1.0.1` (no nightly suffix) | pin a specific nightly, record the reason in `DECISIONS.md`, clean stale typedef dirs in bootstrap/CI |

Also: `fs.watch` is not recursive on Windows, so the watcher subscribes to every subdirectory and
re-scans on `rename`; `fs.mkdir` throws on existing directories, so `fs_extra.ensureDir` checks
`fs.exists` first; `fs.move` is used for atomic writes.

## 4. Preparation plan (as executed)

### 4.1 P0 — repository hygiene

Rebuild `.gitignore` (track `rokit.toml`, `.luaurc`, `stylua.toml`; ignore build artifacts), add
aliases to `.luaurc`, vendor batteries, add the test harness, CI matrix, README/LICENSE/CHANGELOG,
`.styluaignore`, and fix `.vscode/settings.json`.

**Gate:** clone → `rokit install` → `lute run tests/run.luau` gives a clean run; `stylua --check`
and `lute lint src` are clean.

### 4.2 P1 — infrastructure and utilities

`src/types.luau`, `src/utils/{errors,ui,fs_extra,jsonx,jsonc,toml_writer,args}.luau`,
`src/tools/runner.luau`, plus tests (`jsonc`, `toml_writer`, `args`, `fs_extra`).

**Gate:** tests green; `lute check src tests` clean; `stylua --check` clean.

### 4.3 P2 — config, state, generators, editors

`core/{config,context,state}`, generators for `.luaurc`, `stylua.toml`, Rojo project files, darklua
profiles, `.gitignore`, `rokit.toml`, `pesde.toml`, and the VS Code editor integration, plus tests.

**Gate:** running generators twice reports “nothing changed” (every `writeIfChanged` returns false).

### 4.4 P3 — templates and commands

Templates as `.luau` modules, `tools/git`, `commands/{create,sync,doctor,hooks}`, `main.luau` with
routing, colour control and a single error handler; every exit path calls `process.exit` explicitly.

**Gate:** `init` in an empty directory produces a valid project; missing git identity yields a
warning, not a crash; `sync` is idempotent.

### 4.5 P4 — pipeline

`tools/{rojo,darklua,stylua,luau_lsp,pesde}`, `core/{pipeline,watcher}`,
`commands/{build,dev,check,test,ci,pkg}`. Watcher subscribes to subdirectories and re-subscribes on
new ones; `rojo serve` runs with inherited stdio; `check` runs both steps and returns 1 on any
failure; `test` shells out to the configured runner.

**Gate:** on a reference Roblox project `build --dev` and `build` produce artifacts; editing a file
rebuilds `dist` without races; `check` catches both formatting and type errors.

### 4.6 P5 — build and acceptance

`lute compile src/main.luau --output build/sherpa`; end-to-end scenario on a generated project;
acceptance criteria from the spec; Studio acceptance with the Rojo plugin.

**Gate:** the binary runs on a machine without `src/templates/` next to it, which proves the
templates are embedded.

Rough effort estimate (single session): P0 ≈ 0.5 d, P1 ≈ 1.5, P2 ≈ 2, P3 ≈ 2, P4 ≈ 2.5, P5 ≈ 1.5 →
**~10 days**.

## 5. Missing pieces (closed)

* [x] `src/` — 49 files
* [x] `vendor/batteries/{toml,cli,richterm}.luau` + `collections/deque.luau` + `NOTICE`
* [x] `.luaurc` aliases (`batteries`, `commands`, `core`, `editors`, `generators`, `src`, `templates`, `tests`, `tools`, `utils`)
* [x] `tests/` + `tests/run.luau` (51 cases)
* [x] `.gitignore`: build artifacts ignored, toolchain configs tracked
* [x] `.vscode/settings.json` fixed
* [x] `.github/workflows/ci.yml` (Windows + Linux)
* [x] `README.md`, `LICENSE`, `CHANGELOG.md`, `docs/DECISIONS.md`
* [x] Studio acceptance with the Rojo plugin
* [x] `docs/RELEASE_CHECKLIST.md`

## 6. Decisions (accepted)

| # | Question | Decision |
| :--- | :--- | :--- |
| Q1 | Track toolchain configs | **Yes** (`rokit.toml`, `.luaurc`, `stylua.toml`); `.vscode/`, `.agents/`, `.env` stay local |
| Q2 | Close the `@batteries/*` gap | **Vendor from the Lute repo** and expose them via the `batteries` alias |
| Q3 | `sherpa.toml` in the sherpa repo itself | **No**; scenarios are covered by tests and temp projects |
| Q4 | Studio acceptance for v0.1 | **Yes** — passed, see `docs/acceptance` |
| Q5 | Publish binaries in Releases | v0.1.0 — yes, see `docs/RELEASE_CHECKLIST.md` |
| Q6 | Lute version pin | Nightly `1.0.1-nightly.20261210`; move to stable `1.0.1` once released and re-run the matrix |

## 7. Risks

| ID | Risk | Mitigation |
| :--- | :--- | :--- |
| R1 | Lute is unstable: `onSignal` only in nightly, no `@batteries`, non-recursive `fs.watch` | pin an exact nightly, smoke-test those three items in CI, vendor batteries |
| R2 | `darklua` sourcemap behaviour varies by version/OS | pin 0.19.0, e2e test for require conversion |
| R3 | Hanging process (watcher keeps the loop alive) | every command path ends in `process.exit`; `xpcall` + cleanup; smoke test for termination |
| R4 | ANSI colours on old Windows consoles | `richterm` supports `nocolor`; `--no-color` and `NO_COLOR` |
| R5 | Spec drifts from the engine | deviations recorded in `DECISIONS.md` |
| R6 | Nightly builds may disappear | pin recorded in `DECISIONS.md`, binary cached in CI |
| R7 | `lute format` looks like a stylua replacement | formatter is stylua only |

## 8. Next steps

1. Translate documentation (done — English).
2. Pass [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md).
3. Push `main`, tag `v0.1.0`, publish the GitHub release with binaries.
