# Sherpa — concept for a CLI orchestrator for the Luau and Roblox ecosystem

## 1. Mission and the problem it solves

Modern Luau/Roblox development requires manual setup and constant synchronisation of a whole zoo of
tools and configs: `default.project.json`, `.darklua.json`, `stylua.toml`, `.luaurc`, `pesde.toml`,
`luau-lsp` and editor settings, plus a complex dev pipeline built from several parallel watchers.

**Sherpa** is a single source of truth and a pipeline orchestrator for Luau projects. The developer
describes the project in one minimal `sherpa.toml`, and `sherpa` takes over config generation, IDE
setup, path resolution into the Roblox DataModel, the dev/build cycle, static checks and CI.

---

## 2. Key architectural principles

1. **Single source of truth (`sherpa.toml`):** one human-readable config file with smart defaults
   (convention over configuration) and `[tools.*]` escape hatches for overriding the underlying
   utilities.
2. **Hybrid repository cleanliness:**
   * `.sherpa/` (git-ignored) holds every generated and temporary artifact (`sourcemap.json`,
     `build.project.json`, `darklua.*.json`, `dist/`, `state.json`, the `globalTypes.d.luau` cache).
   * The project root keeps only the mandatory ecosystem files (`pesde.toml`, `pesde.lock`,
     `.luaurc`, `stylua.toml`, `default.project.json`), which VS Code collapses under
     `sherpa.toml` via `explorer.fileNesting`.
3. **Race-free pipeline:** `sherpa dev` does not start watchers blindly in parallel; it controls the
   order of steps (`fs.watch` → debounce → `rojo sourcemap` on structural changes → `darklua process`
   → `rojo serve`).
4. **No reinventing the package manager (v0.1):** dependency management is delegated to `pesde` with
   automatic post-hooks (updating `.luaurc` and `sourcemap.json`).
5. **Native stack (Lute):** the tool is written in Luau for the **Lute** runtime and compiled into a
   single self-contained binary with `lute compile`. This reuses ecosystem knowledge and, later,
   allows `@std/syntax` to analyse code and repair package types.

---

## 3. Extensibility model: Tools, Tasks, and External Subcommands

Sherpa intentionally separates project automation into three distinct layers to avoid turning
`sherpa.toml` into an unreadable build script or bloating the core CLI binary:

| Layer | Mechanism | Responsibility | When to use |
| :--- | :--- | :--- | :--- |
| Toolchain | `rokit.toml` | Binary version pinning and installation (stylua, rojo, darklua, lune, lute, rocale-cli). | You need reproducible versions of external compilers, linters or runtimes across machines and CI. |
| Workflow | `[tasks]` & `[hooks]` | Project-specific shell commands bound to build lifecycles (`pre_build`, `post_build`, `pre_check`, `pre_test`) and file watchers (`sherpa dev`). | You are orchestrating build steps, code generation or asset pipelines tied to this repository. |
| CLI extensions | `sherpa-<name>` (`.sherpa/bin/` or `PATH`) | Standalone, language-agnostic subcommands (`sherpa <name>`) with direct stdio/TTY and raw argument passthrough. | You are building complex interactive tools, studio-internal utilities or global workflows independent of the build loop. |

### Why external subcommands exist alongside `[tasks]`

1. **Clean argument and TTY handling:** `sherpa task` executes commands through a platform shell
   (`sh -c` / `cmd /c`) and requires `--` to forward flags. External subcommands receive raw
   arguments and inherited stdio directly, avoiding shell-escaping edge cases, especially on Windows.
2. **Project-local isolation (`.sherpa/bin/`):** not every tool is published on GitHub Releases for
   Rokit to install. `.sherpa/bin/` (git-ignored) provides a standard, zero-pollution location for
   project-compiled Lute scripts or private studio binaries without modifying the developer's global
   `PATH`.
3. **Cross-repository reuse:** a global `sherpa-<name>` binary in `PATH` extends sherpa across every
   project on the machine without duplicating `[tasks]` definitions in every `sherpa.toml`, and
   automatically surfaces under `External commands:` in `sherpa help`.

External subcommands are still separate processes, so sherpa provides a read-only context contract
instead of sharing runtime state: `sherpa metadata` prints normalized project JSON, and the
`SHERPA_*` environment variables expose paths, runtime, plugin configuration and sync state to
`sherpa-<name>`. Plugin-specific settings live in raw `[plugins.<name>]` tables. This keeps the
extension mechanism language-agnostic while avoiding a second configuration file.

---

## 4. Supported runtimes and targets

| Runtime (`runtime`) | Allowed targets (`target`) | Pipeline specifics |
| :--- | :--- | :--- |
| `roblox` | `game`, `plugin`, `package` | Rojo (`sourcemap`, `serve`, `build`), Darklua (`convert_require` into the DataModel), `globalTypes.d.luau` |
| `lune` | `general`, `package` | direct execution via `lune`, `.luaurc` aliases, optional `darklua` for builds |
| `lute` | `general`, `package` | native execution via `lute`, `.luaurc` aliases |

---

## 5. CLI interface

| Command | Purpose |
| :--- | :--- |
| `sherpa init` | interactive project wizard: runtime → editor autodetection (with skip) → target → scaffolding → `sync` → `git init` and the first commit. |
| `sherpa sync` | generate/update all configs (`.luaurc`, `stylua.toml`, `rojo`, `darklua`) and safely patch IDE settings. Also runs automatically when `sherpa.toml` changes. |
| `sherpa dev` | dev mode: initial build + `rojo serve` + a smart `src/` watcher that rebuilds paths through `darklua`. |
| `sherpa build [--dev]` | one-shot build. Defaults to the `prod` profile (minification, constant inlining, `.rbxl`/`.rbxm` output). |
| `sherpa check` | static quality gate: `stylua --check` + `luau-lsp analyze` (with `sourcemap.json` and `globalTypes.d.luau`). |
| `sherpa test [-- args]` | run tests through the configured runner (`lune`, `lute`, `rocale`). |
| `sherpa run [-- args]` | run the Lune/Lute entrypoint once. |
| `sherpa task [<name>] [-- args]` | run a `[tasks]` command, or list tasks and hooks. |
| `sherpa ci` | strict fail-fast pipeline for CI: `pesde install --locked` → `sync` → `check` → `test` → `build`. |
| `sherpa doctor` | environment diagnostics: binaries and versions, config validity, the Rojo plugin in Studio, IDE settings conflicts. |
| `sherpa hooks install` | safe installation of a Git `pre-commit` hook (runs `sherpa check`) with support for existing hooks and `uninstall`. |
| `sherpa add / install / upgrade` | pass-through to `pesde` keeping the TTY, with a post-hook that refreshes `.luaurc` and `sourcemap.json`. |
| `sherpa metadata [--format-version=1]` | print normalized project metadata (resolved profiles, paths, raw plugin tables) as deterministic JSON. |
| `sherpa <name>` | external subcommand: `sherpa-<name>` from `.sherpa/bin/` or `PATH`, with `SHERPA_*` project context. |
| `sherpa help [command]` | the command list, or syntax and a description for a single command; `--help` prints the same overview. |

---

## 6. `sherpa.toml` schema

```toml
[project]
name = "my-project"
runtime = "roblox"            # "roblox" | "lune" | "lute"
target = "game"               # roblox: game|plugin|package; lune: general|package; lute: optional
src = "src"                   # default: "src"

[aliases]
shared = "src/shared"
server = "src/server"
client = "src/client"

[editor]
type = "vscode"               # "vscode" | "zed" | "neovim" | "none"
nesting = true                # default: true

[build.dev]
sourcemap = true

[build.prod]
minify = true
inline_constants = true
define = { DEV = false }
output = "build/game.rbxl"

[test]
runner = "lune"               # "lune" | "lute" | "rocale"
entrypoint = "tests/init.luau"

[check]
strict = true
format = true

# Optional escape hatches (merged over the defaults)
[tools.stylua]
column_width = 100
indent_type = "Spaces"
indent_width = 4

[tools.darklua]
extra_rules = []

[tools.rojo]
port = 34872

# Raw, plugin-owned configuration; the schema belongs to the plugin
[plugins.deploy]
universe_id = 123456789
place_id = 987654321
```

---

## 7. Roadmap

The roadmap is organized by capability track rather than by release number. Version numbers follow
SemVer and are assigned when a track is released; patch releases are for fixes only.
The existing `0.1.0`–`0.1.4` tags are kept as the historical MVP line; starting with the next minor
line, feature work ships as a new `0.x.0` and `0.x.y` releases are fixes only.

### MVP

**Status:** shipped in the `0.1.x` line; distribution is the current follow-up.

`sherpa.toml`, `init`, `sync` (including the VS Code JSONC patcher and fileNesting), `dev`, `build`,
`check`, `test`, `ci`, `doctor`, `hooks`, `pesde` forwarding, presets for all three runtimes,
runtime typedefs, `sherpa run`, Lune/Lute pipelines, `lute check`/`lute lint`, `doctor --fix` and
automatic `roblox_packages` linking.

Current priority: publish `install.sh` for Linux, WinGet (`movloat.sherpa`) and the Homebrew tap,
and keep Rokit as the recommended installation path. SignPath code signing is deferred.

### Tasks

**Status:** delivered in `0.1.3`.

`[tasks]` + `sherpa task` with lifecycle hooks (`pre_build`, `post_build`, `pre_check`, `pre_test`),
watched tasks inside `sherpa dev`, `[build.profiles.<name>]` with `inherits` and per-profile
artifacts. Future task-related improvements are regular feature releases, not a roadmap gate.

### External subcommands (plugins)

**Status:** initial `sherpa-<name>` support in `0.1.3`; read-only context and `[plugins.<name>]` are
the current extension work.

External executables in `.sherpa/bin/` or `PATH`, `SHERPA_*` environment variables,
`sherpa metadata --format-version=1`, and plugin-owned configuration tables. The next step is to
publish the plugin context contract and use it as the basis for the plugin registry track.

### Workspaces

A root `[workspace]` manifest with `members`, aggregated `check`/`test`/`ci`, `-p <name>` targeting,
and local package aliases wired into each member.

### Plugin registry

Discovery, versioning and distribution of `sherpa-*` plugins after the plugin contract is stable.
The registry should complement Rokit/pesde rather than replace them; it is not a gate for the MVP or
the plugin-context release.

### Minor releases (not roadmap gates)

`sherpa logs`, additional editor support (Zed, Neovim), incremental check/build caching and other
small QoL features will ship as feature (minor) releases when ready.
