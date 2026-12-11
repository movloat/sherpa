# Decisions

Records the infrastructure agreements and the technical deviations from `docs/AGENT_SPEC.md`.
Deviations reference the plan (`PLAN.md` §3.x).

## Repository layout

| # | Question | Decision |
| :--- | :--- | :--- |
| Q1 | Which toolchain files to track | `rokit.toml`, `.luaurc`, `stylua.toml`, `.styluaignore`, `vendor/` are **tracked**. `.vscode/`, `.agents/`, `.env` stay local |
| Q3 | `sherpa.toml` inside the sherpa repository | **No.** The tool does not manage itself; scenarios are covered by `tests/` and temporary projects |
| Q5 | Publishing binaries in Releases | Done for v0.1.0 via the release checklist |
| Q6 | Lute version | Pinned to **nightly** `luau-lang/lute@1.0.1-nightly.20261210`: only this line has `process.onSignal` and `fs.move`. Switch to stable `1.0.1` when published and re-run the matrix |

## Technical decisions

1. **`@batteries/*` are vendored, not a dependency (PLAN §3.1).** Lute 1.0.1-nightly does not expose
   batteries at runtime (`@batteries is not a valid alias`) even though they live in its repository.
   `toml`, `richterm`, `cli` and `collections/deque` are copied into `vendor/batteries/` and exposed
   through the `batteries` alias in `.luaurc`. `collections/deque` is required by `@std/fs` and
   `@std/test/runner` themselves — without it they fail to load.
2. **TOML writing is our own, TOML reading is vendored (PLAN §3.1).** `@batteries/toml.deserialize`
   is fine for `sherpa.toml`, but its `serialize` loses nesting (verified), so `stylua.toml` and
   `sherpa.toml` are written by `src/utils/toml_writer.luau`.
3. **Sourcemap lives in the project root (PLAN §3.5).** `darklua` resolves sourcemap `filePaths`
   relative to the sourcemap file, so a sourcemap inside `.sherpa/` silently breaks require
   conversion. We write `sourcemap.json` to the root and pass `"rojo_sourcemap": "../sourcemap.json"`
   from configs in `.sherpa/`.
4. **Formatting is stylua only (PLAN §3.9).** The experimental `lute format` does not normalise
   indentation and is used neither in CI nor in `sherpa check`. Linting is `lute lint`.
5. **Tests use `@std/test` + `lute run tests/run.luau` (PLAN §3.8).** There is no `lute test` command.
6. **`process.onSignal` instead of heuristics (PLAN §3.3).** `sherpa dev` closes watchers on
   `SIGINT`/`SIGTERM`/`SIGBREAK`; children run with `stdio = "inherit"`.
7. **`luau-lsp` for lute/lune runs with `--platform=standard` (PLAN §3.6).** Analysing with the
   default `roblox` platform produces false errors; for Roblox we pass `--sourcemap` and
   `--definitions`.
8. **Project files are written only through `writeIfChanged`.** A repeated `sync` must not touch the
   disk, otherwise `luau-lsp` and `rojo` re-index for nothing.

## v0.1 implementation deviations

1. **`init.luau` modules were renamed:** `src/commands/init.luau` → `src/commands/create.luau`,
   `src/editors/init.luau` → `src/editors/editors.luau`,
   `src/templates/init.luau` → `src/templates/templates.luau`.
   Reason: in Lute 1.0.1 a module named `init.luau` inside a directory becomes a leaf module — it
   cannot be required through an alias (`could not resolve child component "init"`), and relative
   `require("./child")` calls from inside it do not resolve. Verified on 1.0.0 and 1.0.1-nightly.
2. **Templates use alias requires** (`require("@shared/greeting")`) instead of
   `../shared/greeting`: in Roblox mode `luau-lsp` treats a relative path as an instance path and
   fails with `Unknown require: game/...`. Aliases from `.luaurc` are understood by both `luau-lsp`
   and `darklua`.
3. **`init`/`sync` create `rokit.toml` and `pesde.toml` when missing:** without `rokit.toml` the
   rokit shims for `stylua`/`darklua`/`rojo`/`luau-lsp` fail with
   `Failed to find tool 'x' in any project manifest file`; pesde requires `scope/name` and
   `[target] environment`, so we generate `<name>/<name>` and the environment matching the runtime.
4. **`init` supports non-interactive mode:** `--yes`, `--name=`, `--runtime=`, `--target=`,
   `--editor=`. The same flags drive the e2e runs.
5. **`ci` passes `--locked` only when `pesde.lock` exists**, otherwise plain `pesde install`: on a
   fresh project `--locked` fails with `lockfile is out of sync`.
6. **`check` generates `sourcemap.json` itself** when missing. For `roblox` the analysis runs with
   `--platform=roblox --sourcemap=sourcemap.json --definitions=@roblox=.sherpa/globalTypes.d.luau`;
   for `lune`/`lute` with `--platform=standard`.
7. **`rojo_sourcemap` in darklua configs is `../sourcemap.json`:** the config lives in `.sherpa/`,
   the path resolves relative to the config, while `filePaths` inside the sourcemap resolve relative
   to the sourcemap in the root.
8. **`utils/jsonx` filters service keys.** Lute 1.0.1 `@std/json` adds a key of type `userdata` to
   every decoded table; without filtering it leaks into generated
   `default.project.json`/`build.project.json` as `"userdata: 0x...": null`.
9. **`doctor` checks two Rojo plugin locations:** local
   `%LOCALAPPDATA%\Roblox\Plugins\*.rbxm*` files and the Creator Store cache at
   `%LOCALAPPDATA%\Roblox\<userId>\InstalledPlugins\13916111004\<version>\Plugin.rbxm`. Previously
   only the first path was checked, so a plugin installed from the Creator Store produced a false
   `[WARN]`.
