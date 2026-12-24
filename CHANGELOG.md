# Changelog

## v1.3.1 - shell detection through Rokit shims and Store pwsh

Released 2026-12-25, built against `docs/AGENT_SPEC.md` on Lute `1.0.1-nightly.20261210`.

Patch release fixing automatic shell completion detection for Rokit-installed sherpa and
Microsoft Store installs of PowerShell 7.

### Fixed

* **Shell detection through Rokit shims.** Rokit's `~/.rokit/bin/sherpa.exe` is a generic launcher
  that starts the real tool as a child process, so the immediate parent was another `sherpa.exe`
  instead of `pwsh.exe`. Detection now walks the ancestor chain (up to eight levels), skips
  launchers named like the running executable, and stops at the first real shell. An unsupported
  interactive shell still blocks the inherited `$SHELL` fallback.
* **Store-installed PowerShell 7 is found.** `runner.which` now recognizes Windows App Execution
  Aliases, whose reparse points `@std/fs` cannot stat. This lets completion setup run
  `pwsh.exe` from the Store install and resolve the PowerShell 7 `$PROFILE` instead of falling
  back to Windows PowerShell.
* **PowerShell profile lookup is safer.** Only absolute `$PROFILE` results are accepted, so a
  relative profile path can no longer create files relative to the current directory.

## v1.3.0 - editor cleanup and automatic shell completions

Released 2026-12-25, built against `docs/AGENT_SPEC.md` on Lute `1.0.1-nightly.20261210`.

This QoL release tidies the VS Code Explorer and lets the `init` wizard configure shell completions
for the shell that launched it.

### Added

* **Editor cleanup in VS Code.** With `editor.nesting = true` (the default), `sherpa sync` nests
  `rokit.toml`, `.gitignore` and `sourcemap.json` under `sherpa.toml` alongside the existing
  generated files, and hides `.vscode` and `.sherpa` through `files.exclude`. Existing user nesting
  patterns and exclusions are preserved. These settings only change Explorer/search presentation;
  files remain available to VS Code, extensions and tools by path.
* **Automatic shell completions in `sherpa init`.** The interactive wizard detects the current shell
  (parent process first, then `$SHELL`), offers to install `sherpa` completions, writes the script
  to a user-level config directory, and adds one idempotent loader block to the shell profile.
  Bash, zsh, fish and PowerShell are supported. `--yes` skips the prompt and leaves the shell
  profile untouched.
* `sherpa init` now prints which files VS Code hides and nests, and the command/config documentation
  explains both the editor presentation settings and the automatic completion locations.

## v1.2.0 - JSON Schema, typo suggestions and shell completions

Released 2026-12-23, built against `docs/AGENT_SPEC.md` on Lute `1.0.1-nightly.20261210`.

This release adds the developer-experience pack: machine-readable configuration schema with IDE
wiring, friendly typo hints for commands and tasks, and shell completion scripts for all common
shells.

### Added

* **JSON Schema for `sherpa.toml`.** `sherpa schema` prints a Draft-07 schema covering every
  documented section and tool option, and `sherpa sync` writes the same schema to
  `.sherpa/sherpa.schema.json`. `sherpa init` prepends the `#:schema` directive to new manifests.
* **VS Code Even Better TOML wiring.** `sherpa sync` merges
  `evenBetterToml.schema.associations` into `.vscode/settings.json` without clobbering existing
  user associations and recommends `tamasfe.even-better-toml`.
* **Typo suggestions.** Unknown commands compare against built-in commands and discovered
  `sherpa-*` plugins; unknown `sherpa task <name>` names compare against `[tasks]`. Close matches
  print `Did you mean ...?` while respecting `--no-color` and `NO_COLOR`.
* **Shell completions.** `sherpa completions <bash|zsh|fish|powershell>` prints a completion script
  covering commands, flags, dependency selectors, presets and runners. The scripts dynamically
  complete `[tasks]` names and `[build.profiles]` names through the lightweight
  `sherpa completions --candidates=tasks|profiles` helper.

## v1.1.0 - declarative tools/packages and package/tool management

Released 2026-12-20, built against `docs/AGENT_SPEC.md` on Lute `1.0.1-nightly.20261210`.

This release turns `sherpa.toml` into the declarative source for Rokit pins and pesde dependencies,
unifies package/tool management behind `pkg`/`tool` selectors, defaults Roblox presets to `rocale`,
and makes `sherpa init` resolve the latest tool releases through Rokit.

### Added

* **Declarative tool and package sections.** `[tools]` is now the source of truth for `rokit.toml`
  pins, and `[packages]` declares pesde `dependencies`, `dev_dependencies`, `peer_dependencies` and
  `indices`. `sherpa sync` generates or updates the corresponding manifest sections while preserving
  unrelated keys and comments. Tool behavior overrides moved to `[tool_options.*]` (legacy
  `[tools.<option>]` tables are still accepted and migrated by tool commands).
* **Unified package/tool management.** `sherpa add | install | update | remove` accept an optional
  `pkg` (pesde, default for backward compatibility) or `tool` (rokit) selector. `sherpa remove` is
  new, `sherpa update` replaces the broken `pesde upgrade` mapping, and `sherpa upgrade` remains a
  deprecated alias. `pkg` commands mirror `pesde add`/`remove` back into `[packages]`; `tool`
  commands capture `rokit add`/`update` changes into `[tools]` and remove pins without deleting
  installed binaries.
* `sherpa metadata` now exposes resolved `tool_pins` and `packages` alongside the existing fields.
* `[tools]` pins are validated to contain an exact Rokit version (`owner/name@1.2.3`), matching
  Rokit's manifest requirements.

### Changed

* Roblox presets (`roblox-game`, `roblox-plugin`, `roblox-package`) and the interactive Roblox
  default now select `rocale` as the test runner; `sherpa init` writes the commented
  `[tool_options.rocale]` skeleton for those presets. `lute` and `lune` remain available via
  `--test=<runner>`.
* `sherpa init` seeds `rokit.toml` with baseline pins, runs one `rokit update` to resolve the latest
  releases, records the resolved exact versions in `[tools]`, and installs them with
  `rokit install --no-trust-check`. `--no-install`, missing Rokit or a failed update keeps the
  baseline versions with a warning.
* Packaging declares Rokit as a dependency: WinGet uses `Rojo.Rokit >= 1.2.0` in
  `Dependencies.PackageDependencies`, and Homebrew depends on `movloat/tap/rokit` (formula pinned to
  `1.2.0`).

## v1.0.0 - project metadata, plugins and distribution

Released 2026-12-20, built against `docs/AGENT_SPEC.md` on Lute `1.0.1-nightly.20261210`.

A distribution and extensibility release: projects can inspect their normalized context through
`sherpa metadata` and external subcommands, the documentation set was rebuilt around a landing-page
README, and release automation ships Linux x86_64, Windows x86_64 and macOS arm64 binaries with
package-manager inputs.

### Added

* **Project metadata and plugin context.** `sherpa metadata [--format-version=1]` prints normalized
  project data (resolved build profiles, absolute paths and raw plugin tables) as deterministic
  JSON. External subcommands (`sherpa-<name>`) now receive read-only `SHERPA_*` environment
  variables, including `SHERPA_PLUGIN_CONFIG` for `[plugins.<name>]` and `SHERPA_SYNC_NEEDED`.
* **`[plugins.<name>]` configuration.** The section is reserved for plugin-owned tables; sherpa
  preserves its contents without validating the schema and exposes it through `sherpa metadata`
  and `SHERPA_PLUGIN_CONFIG`.
* **Contributing and plugin documentation.** Added `CONTRIBUTING.md` and `docs/PLUGINS.md`,
  rewrote `README.md`, `docs/COMMANDS.md` and `docs/CONFIG.md`, refreshed the logo, and removed the
  old `docs/CONCEPT.md`.
* **Windows PE metadata.** Release builds stamp `ProductName`, product/file version, company,
  copyright and original filename on the executable; the Lute bytecode payload is preserved.
* **Linux install script.** `install.sh` installs `sherpa-linux-x86_64` from the latest or a pinned
  release into `$HOME/.local/bin`, with optional `SHA256SUMS` verification.
* **Rokit-compatible zip archives.** The Release workflow publishes `sherpa-windows-x86_64.zip`,
  `sherpa-linux-x86_64.zip` and `sherpa-macos-arm64.zip` next to the raw binaries, and the README
  documents `rokit add --global movloat/sherpa`.
* **macOS arm64 release.** `macos-latest` builds `sherpa-macos-arm64` and
  `sherpa-macos-arm64.zip`; the Homebrew formula installs the macOS arm64 archive on Apple Silicon
  and the Linux x86_64 archive on Linux.
* **Distribution packaging.** Added initial WinGet manifests (`movloat.sherpa`), a Homebrew tap
  formula/template, release jobs for updating both, and `SHA256SUMS` generation in the Release
  workflow. WinGet and Homebrew automation is guarded by `WINGET_ENABLED` and
  `HOMEBREW_TAP_ENABLED`. The initial WinGet manifest pull request
  (<https://github.com/microsoft/winget-pkgs/pull/509752>) is pending moderation, so the WinGet
  variable and secret are intentionally unset and the job is skipped until the package is accepted.

### Changed

* Documentation is organized around a landing-page `README.md` with installation and doc links;
  `CONTRIBUTING.md` covers architecture and quality gates, and `docs/PLUGINS.md` documents the
  external subcommand contract.
* The Release workflow publishes `docs/release-notes/<tag>.md` as the release body, generates
  `SHA256SUMS`, and keeps WinGet and Homebrew publishing opt-in. It authenticates Rokit installer
  downloads with `GITHUB_TOKEN` and accepts a `workflow_dispatch` tag input to republish an
  existing release.
* `README.md` marks WinGet as pending moderation until `microsoft/winget-pkgs#509752` is merged.

### Removed

* Deferred Windows code-signing preparation documentation, artifact configuration and workflow
  steps; release binaries remain unsigned.
* `docs/CONCEPT.md`, replaced by `README.md`, `CONTRIBUTING.md` and `docs/PLUGINS.md`.

## v0.1.4 - modern Luau, split documentation, tool and preset audit

Released 2026-12-16, built against `docs/AGENT_SPEC.md` on Lute `1.0.1-nightly.20261210`.

A cleanup and correctness release: the codebase moved to modern Luau (`const`/`unknown`), the
configuration and command references were split out of the README, the `rocale` test runner is now
configured entirely in `sherpa.toml`, and preset/toolchain behavior was audited end-to-end.

### Added

* **`[tools.rocale]`.** All `rocale-cli run` launch settings now live in `sherpa.toml`:
  `universe_id`, `place_id`, `load_project` / `load_place` / `load_version`, `output`, `timeout`,
  `poll_interval`, `lua_globals`, `binary_output` and `verbose`. The section is accepted only when
  `[test].runner = "rocale"`, which itself is restricted to Roblox projects and requires the section.
  `sherpa init --test=rocale` writes a commented skeleton, and `sherpa doctor` reports missing
  settings and `ROBLOX_API_KEY`.
* **`docs/CONFIG.md`** — the complete `sherpa.toml` reference: every section and default, preset
  layouts, generated file ownership, tool pins and the `pesde.toml` mapping.
* **`docs/COMMANDS.md`** — the complete command reference with flags and the exact order tools run
  in (`init`, `sync`, `dev`, `build`, `check`, `test`, `ci`, `doctor`, `pesde` passthrough, external
  commands).
* Short package aliases for Roblox projects: `@pkg` -> `./roblox_packages` and `@spkg` ->
  `./roblox_server_packages` (a user alias with the same name wins).
* `rocale-cli` is pinned (`Roblox/rocale-cli@0.1.3`) when it is the selected test runner.
* Rokit-compatible zip release assets (`sherpa-windows-x86_64.zip`, `sherpa-linux-x86_64.zip`) and
  the recommended `rokit add --global movloat/sherpa` installation path in the README.

### Changed

* **Modern Luau throughout `src/` and `tests/`.** Non-reassigned bindings use `const`, non-recursive
  local functions use `const function`; mutable bindings and recursive functions keep `local`.
  Parsed config data uses `unknown` instead of `any` after runtime validation. Generated templates
  and the starter test stay Lune-compatible.
* Strict typing comes from `.luaurc` (`"languageMode": "strict"`); per-file `--!strict` directives
  were removed from sources, tests and templates.
* `pesde.toml` follows the configured paths: `lib = "<project.src>/init.luau"` for packages,
  `bin = "<project.entry>"` for Lune/Lute binaries, and `build_files = ["<project.src>"]` for
  Roblox packages.
* Package presets default `project.entry` to `src/init.luau`, matching their template and
  `pesde.toml` library entry.
* `sherpa dev --profile=<name>` uses the selected profile's `sourcemap` setting at cold start
  instead of always reading `[build.dev]`.
* `sherpa init` rejects a `--runtime` that contradicts the selected preset; `--test=rocale` and the
  interactive runner menu only offer rocale for Roblox.
* `sherpa test` builds `rocale-cli run --script <entrypoint>` plus `[tools.rocale]` options and
  forwards extra arguments after the configured ones.
* `README.md` was reduced to a landing page; configuration and command details moved to the two new
  documentation files.

### Fixed

* `sherpa test` invokes `rocale-cli` with its real `run --script` interface instead of passing the
  script as a bare positional argument.
* `sherpa init` no longer commits into an existing repository (including a parent repository that
  contains the new project directory); it only auto-commits a repository it initialized itself.
* Preset and toolchain pins are documented and covered by tests (including non-default test
  runners); `sherpa doctor` checks the selected rocale setup.

## v0.1.3 - custom tasks, build profiles and external commands

Released 2026-12-12, built against `docs/AGENT_SPEC.md` on Lute `1.0.1-nightly.20261210`.

The gap to a Cargo-style workflow: project-specific steps and intermediate builds now live in
`sherpa.toml` instead of a `Makefile`, and niche tools no longer have to be compiled into sherpa.

### Added

* **`[tasks]` and `sherpa task <name> [-- args]`.** A task is a command line run through the platform
  shell (`cmd /c`, `sh -c`) from the project root: `assets = "asphalt sync"` or
  `gen = { cmd = "lute run scripts/gen.luau", watch = ["data/**/*.json"] }`. `sherpa task` without a
  name lists the tasks, their watch globs and the hooks that use them; forwarded arguments are
  quoted when they need it.
* **Lifecycle hooks.** `[hooks] pre_build`, `post_build`, `pre_check`, `pre_test` name tasks to run
  around `sherpa build`, the `sherpa dev` cold start, `sherpa check` and `sherpa test`. A failing hook
  stops the command with its exit code, so `sherpa ci` fails with it.
* **Watched tasks in `sherpa dev`.** A task with `watch` globs runs before the rebuild of the batch
  that touched its files, and the directories of those globs join the watcher (previously only `src/`
  and `sherpa.toml` were watched). Glob syntax: `*` within a segment, `?`, and `**` for any depth.
* **`[build.profiles.<name>]`.** Named build profiles with `inherits` (default `prod`), their own
  `minify`/`inline_constants`/`sourcemap`, `define` (merged over the parent) and `output`.
  `sherpa build --profile=<name>` and `sherpa dev --profile=<name>` use them; `sync` writes
  `.sherpa/darklua.<name>.json` for every profile. `dev` and `prod` stay built in and `--dev` remains
  an alias for `--profile=dev`.
* **External subcommands.** `sherpa <name>` falls back to `sherpa-<name>` in `.sherpa/bin/` and then
  on `PATH`, forwards its arguments verbatim, keeps stdio attached and propagates the exit code.
  `sherpa help` lists what it found under `External commands:`.
* `src/utils/glob.luau` — a dependency-free glob matcher (`*`, `?`, `**`), and
  `@tools/runner.shellArgv` for shell command lines.

### Changed

* `[build.dev]` and `[build.prod]` normalize to one profile shape, so `sourcemap`, `minify`,
  `inline_constants`, `define` and `output` are accepted in every profile, not just in `prod`.
* `sherpa build` produces the artifact named by the selected profile's `output` instead of always
  reading `[build.prod].output`; building the `dev` profile with an `output` set now works too.
* The watcher reports absolute paths (`core/watcher.luau` `Batch.files`), because a task glob needs
  the directory, not just the basename.
* `sherpa dev` on Lune/Lute reruns the entrypoint only when a file under `src/` (or the entrypoint
  itself) changed; a watched `data/` file now triggers its task without restarting the app.

### Fixed

* An unknown command exited through an uncaught `errors.usage` and printed a Lua stack trace instead
  of a single error line; it now reports the command and exits 2 (or runs the `sherpa-<name>` plugin).

## v0.1.2 - zero-setup bootstrap and Lune/Lute parity

Released 2026-12-12, built against `docs/AGENT_SPEC.md` on Lute `1.0.1-nightly.20261210`.

A new project now comes out of `sherpa init` ready to build, check and test on all three runtimes:
the toolchain is installed for the preset, the editor types are wired, and the Lune and Lute
pipelines do more than run darklua over the sources.

### Added

* **Presets.** `sherpa init` starts with one of seven presets — `roblox-game`, `roblox-plugin`,
  `roblox-package`, `lune-app`, `lune-package`, `lute-app`, `lute-package` — selectable in the
  wizard or with `--preset=<name>`. `lute-package` gained a real template (it reused `lute-general`).
* **The toolchain installs itself.** `init` writes the preset-aware `rokit.toml`, runs
  `rokit install --no-trust-check` (skip with `--no-install`) and reports what it installed.
* **Runtime typedefs.** `sync` runs `lune setup` / `lute setup` in a scratch directory under
  `.sherpa/` and merges the resulting aliases (`@lune`, `@std`, `@lute`, `@transform`, `@lint`) into
  the generated `.luaurc`. A fresh Lute project no longer fails `sherpa check` with
  `Unknown require: .../@lute/process.lua`.
* **Test setup in the wizard.** `--test=lute|lune|rocale|none` (or the preset default) writes `[test]`
  and scaffolds `tests/run.luau` with a starter test that passes on both Lune and Lute.
* **VS Code out of the box.** `sync` writes `.vscode/extensions.json` (luau-lsp, Stylua, plus Rojo on
  Roblox) and `.vscode/tasks.json` (`sherpa: dev`, `build`, `check`, `test`), both merged into
  existing files instead of overwritten. Toggle with `[editor].extensions` / `[editor].tasks`.
* **`sherpa run [-- args]`** — run the entrypoint once on Lune or Lute.
* **Lune/Lute dev loop.** `sherpa dev` no longer starts a watcher that has nothing to do: it runs the
  entrypoint and re-runs it on every change.
* **Lune/Lute builds.** `build.prod.output` now produces a real artifact for every runtime:
  `rojo build` (`.rbxl`), `lune build` (standalone executable) or `lute compile` (native binary).
* **Lute gates in `sherpa check`.** `lute check` and `lute lint` run on the `lute` runtime
  (`[check].lute`, default `true`), next to `stylua --check` and `luau-lsp analyze`.
* **`sherpa doctor --fix`** — runs `rokit install` and `sync`, then reports. `doctor` also checks the
  tools the preset actually needs, `rokit` itself, and whether the runtime typedef alias is present.
* **`project.entry`** (`src/main.luau` by default) names the Lune/Lute entrypoint.

### Changed

* `rokit.toml` is generated per preset: `stylua` and `luau-lsp` everywhere, plus `rojo`/`darklua` on
  Roblox, `lune` on Lune, `lute` on Lute, and the `[test]` runner when it has a pin. A pure Lune or
  Lute project no longer installs Rojo.
* A generated `rokit.toml` carries a `# sherpa-managed` marker and is regenerated on `sync`, so a
  preset switch drops tools that are no longer needed. A hand-written file only gains the pins it is
  missing — nothing of yours is removed.
* `pesde` is no longer pinned in `rokit.toml` (rokit would ask for trust on every install); it stays
  a `PATH` tool reported by `doctor`. `lune` and `lute` are pinned by version.
* darklua is a Roblox-only step. Lune and Lute resolve `.luaurc` aliases themselves, so `sherpa dev`/
  `build` hand the sources to the runtime and skip the `require` rewrite.
* `sherpa add` / `sherpa install` / `sherpa sync` link `roblox_packages/` and
  `roblox_server_packages/` into `default.project.json` themselves instead of telling you to run
  `sherpa sync --force-rojo`.
* `luau-lsp analyze` ignores the home-directory typedef stores (`**/.lune/**`, `**/.lute/**`);
  otherwise it analysed Lute's own typedefs and failed a clean project with dozens of type errors.

### Fixed

* `sherpa check` on Lute projects reported `Unknown require: .../@lute/process.lua` — the typedefs
  and the aliases that point at them were never generated.
* `lute compile` with an absolute entry path produced a binary that died at startup with
  `error requiring module "@lute/process": could not reset to requiring context`. The compilers now
  receive the entry relative to the project root.
* `sherpa init --runtime lute` (space-separated) was parsed as the flag `runtime=true` plus a
  positional directory named `lute`, silently creating the project in a subdirectory. `init` now
  reports an unknown runtime instead of guessing.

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
