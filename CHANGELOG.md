# Changelog

## v0.1.1 - English CLI, packages in Studio

Released 2026-12-12, built against `docs/AGENT_SPEC.md` on Lute `1.0.1-nightly.20261210`.

### Added

* `sherpa help [command]` — the full command list, plus per-command syntax and a description.
  `sherpa --help` still works and now prints the same overview.
* README: `PATH` setup snippets for bash/zsh and PowerShell.

### Changed

* Every user-facing CLI string is English: help text, wizard prompts and labels, status lines,
  errors, and the comments written into generated files. Templates now greet with `Hello, <name>!`.
* CLI output is ASCII-only (`+`, `x`, `-`, `->` instead of `✔`, `✖`, `—`, `→`), so it renders the
  same on every console; ANSI colors are unaffected.
* The generated `.gitignore` block also ignores `sourcemap.json` and the pesde install directories
  (`roblox_packages/`, `luau_packages/`, `lune_packages/`), so `sherpa install` does not leave
  vendored packages staged for commit.
* `sherpa dev` builds into `.sherpa/dist-dev` and serves `.sherpa/dev.project.json`, while
  `sherpa build` keeps `.sherpa/dist`. The two commands no longer compete for one directory.
* `ui.confirm` accepts `y/yes/n/no` only.
* `docs/DECISIONS.md`, `docs/PLAN.md` and `docs/acceptance/` were removed; the specification and the
  release checklist are the surviving documents.

### Fixed

* Windows consoles with a legacy code page (437, 866, 1251) rendered `ΓÇö` and `ΓåÆ` instead of `—`
  and `→`: the process writes UTF-8 while the console decodes it with the OEM code page. The CLI no
  longer emits non-ASCII characters, so the output is identical on 437, 866, 1251 and 65001.
* `sherpa init` ignored `y`/`n` in confirmations and any answer in the numbered menus: Lute's
  `io.read` returns the line together with its terminator, so `"y\r\n"` was never equal to `"y"`.
  Answers are now split, trimmed and compared case-insensitively, and answers read from a pipe are
  buffered, so `printf 'y\ndemo\n1\n1\n2\n' | sherpa init .` drives the wizard.
* `sherpa init` could write `pesde.toml` with a newline inside the package name
  (`name = "demo\n/demo\n"`), after which pesde refused to load the project
  (`package scope ... contains characters outside a-z, 0-9, and _`). The generator now slugifies the
  project name to `a-z`, `0-9` and `_` (`My Game` -> `my_game/my_game`), `project.name` is trimmed
  and rejects control characters, and `sherpa sync` repairs an invalid name in an existing manifest
  without touching the rest of the file.
* `pesde.toml` never declared an index, so the first dependency broke resolution:
  `failed to build dependency graph / index named default not found in manifest`. pesde does not
  assume a registry, so the generated manifest now carries
  `[indices] default = "https://github.com/pesde-pkg/index"`, and `sherpa sync` appends that section
  to an existing manifest that has dependencies but no indices.
* `sherpa build` (or `sherpa check`) next to a running `sherpa dev` killed the Rojo server: both used
  `.sherpa/dist`, and the build wiped the directory Rojo was watching, which makes Rojo 7.7.1 panic
  (`change_processor.rs`, `Os { code: 2 }`). They now use separate trees.
* After `sherpa add` / `sherpa install`, `roblox_packages/` was not linked in
  `default.project.json`, so packages never showed up in Studio until a manual
  `sherpa sync --force-rojo`. sherpa now warns after installing, and `sherpa doctor` reports whether
  the directory is linked.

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
