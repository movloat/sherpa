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

## 3. Supported runtimes and targets

| Runtime (`runtime`) | Allowed targets (`target`) | Pipeline specifics |
| :--- | :--- | :--- |
| `roblox` | `game`, `plugin`, `package` | Rojo (`sourcemap`, `serve`, `build`), Darklua (`convert_require` into the DataModel), `globalTypes.d.luau` |
| `lune` | `general`, `package` | direct execution via `lune`, `.luaurc` aliases, optional `darklua` for builds |
| `lute` | `general`, `package` | native execution via `lute`, `.luaurc` aliases |

---

## 4. CLI interface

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
| `sherpa <name>` | external subcommand: `sherpa-<name>` from `.sherpa/bin/` or `PATH`. |
| `sherpa help [command]` | the command list, or syntax and a description for a single command; `--help` prints the same overview. |

---

## 5. `sherpa.toml` schema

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
```

---

## 6. Roadmap

* **v0.1 (MVP prototype):** `sherpa.toml`, `init`, `sync` (including the VS Code JSONC patcher and
  fileNesting), `dev`, `build`, `check`, `test`, `ci`, `doctor`, `hooks`, `pesde` forwarding.
* **v0.1.2 (bootstrap and runtime parity):** presets for all three runtimes, `rokit install` from
  `init`, runtime typedefs (`lune setup` / `lute setup`) merged into `.luaurc`, `.vscode/`
  `extensions.json` + `tasks.json`, `sherpa run`, Lune/Lute dev and build pipelines, `lute check` /
  `lute lint` gates, `doctor --fix`, automatic `roblox_packages` linking.
* **v0.1.3 (workflow):** `[tasks]` + `sherpa task` with lifecycle hooks (`pre_build`, `post_build`,
  `pre_check`, `pre_test`), watched tasks inside `sherpa dev`, `[build.profiles.<name>]` with
  `inherits` and per-profile artifacts, external subcommands (`sherpa-<name>`).
* **v0.1.4 (modern Luau and docs):** modern `const`/`unknown` syntax, split configuration and command
  references (`docs/CONFIG.md`, `docs/COMMANDS.md`), `[tools.rocale]` settings, and a preset/toolchain
  audit (`pesde` paths, Roblox package build files, safer git initialization).
* **v0.2 (QoL & DX):** broader editor support (Zed, Neovim), a `sherpa logs` command (reading and
  formatting Roblox Studio logs), pinning `sherpa` itself in `rokit.toml`.
* **v0.3 (workspaces):** a root `[workspace]` manifest with `members`, aggregated `check`/`test`/`ci`,
  `-p <name>` targeting, and local package aliases wired into each member.
* **v0.4 (unified package layer and caching):** a registry adapter (`wally` + `pesde` + `git`),
  automatic repair of exported types (`.d.luau`) on top of Lute's `@std/syntax`, and incremental
  check/build caching keyed by source hashes.
