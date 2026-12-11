# Changelog

## v0.1.0 — first working prototype

Built against `docs/AGENT_SPEC.md` on Lute `1.0.1-nightly.20261210`.

### Commands

* `sherpa init` — project wizard (interactive and `--yes` mode), template scaffolding,
  `pesde.toml`, `rokit.toml`, and the initial commit when a git identity is configured.
* `sherpa sync` — generates `.luaurc`, `stylua.toml`, `.sherpa/darklua.*.json`,
  `default.project.json` (only when missing), `.sherpa/build.project.json`, `.gitignore` block
  and `.vscode/settings.json` patch; downloads `globalTypes.d.luau` for Roblox.
* `sherpa dev` — cold start, `src/` watcher (re-subscribes to new subdirectories), `rojo serve`,
  clean shutdown on `SIGINT`/`SIGTERM`/`SIGBREAK`.
* `sherpa build [--dev]` — `darklua` into `.sherpa/dist`; for `prod` with `build.prod.output` also
  `rojo build`.
* `sherpa check` — `stylua --check` + `luau-lsp analyze` with a status table.
* `sherpa test [-- args]` — runs through `lune`/`lute`/`rocale`.
* `sherpa ci` — `pesde install` → `sync` → `check` → `test` → `build` (fail-fast).
* `sherpa doctor` — tool versions, configs, state, Rojo plugin, VS Code settings.
* `sherpa hooks install|uninstall` — Git `pre-commit` with markers.
* `sherpa add|install|upgrade` — pass-through to `pesde` plus `sync` and `rojo sourcemap`.

### Infrastructure

* Vendored `batteries` (toml, richterm, cli, collections/deque) — Lute 1.0.1 does not expose them
  at runtime; wired through the `batteries` alias in `.luaurc`.
* `@std/test` suite (51 cases), CI for Windows and Ubuntu, standalone binary via `lute compile`.
