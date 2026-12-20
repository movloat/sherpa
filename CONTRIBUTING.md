# Contributing to Sherpa

Thanks for contributing to Sherpa. This guide covers the project's architecture, the types of contributions accepted, local setup, and quality checks.

## Types of Contributions

Sherpa accepts pull requests across **three distinct areas**:

| PR Category | Repository Paths | Scope |
| :--- | :--- | :--- |
| **1. Core CLI** | `src/core/`, `src/commands/`, `src/utils/` | CLI routing, config parsing/validation, file watcher serialization, task runner, and internal helpers. |
| **2. Ecosystem Integrations** | `src/editors/`, `src/generators/`, `src/templates/`, `src/tools/` | Managed tool adapters (`rojo`, `darklua`, `stylua`, `luau-lsp`, `rocale`), config generators, project templates, and IDE integrations (`vscode`, `zed`, `neovim`). |
| **3. Community Subcommands** *(upcoming)* | `subcommands/` *(root)* | Community plugin manifests for external `sherpa-<name>` binaries. **Note:** This directory opens with the upcoming **Plugin Registry** release. Plugins can be written in any language as long as they compile to a standalone executable and consume Sherpa's context contract (see [docs/PLUGINS.md](docs/PLUGINS.md)). |

> **Before opening a PR:** Check whether your idea belongs in Core, an Integration, or a standalone `sherpa-<name>` plugin. For large changes or new built-in commands, open an issue first to align on design.

---

## Architecture Overview

Sherpa is written in **Luau** for the **Lute** runtime and compiled into a standalone binary via `lute compile`.

### Core Design Principles
* **Single source of truth:** Users declare intent in `sherpa.toml`. Derived configs (`.luaurc`, `stylua.toml`, `default.project.json`, darklua profiles, `.vscode/*`) are generated and synchronized automatically.
* **Clean workspace:** Ephemeral build artifacts, sourcemaps, type caches (`globalTypes.d.luau`), and state hashes live inside `.sherpa/` (git-ignored).
* **Deterministic, race-free pipeline:** File watchers never run tools blindly in parallel. `sherpa dev` serializes steps (`fs.watch` → debounce → watched tasks → `rojo sourcemap` → `darklua` → `rojo serve`).
* **Delegation over reinvention:** Package management stays in `pesde` and tool installation stays in `rokit`, wrapped with post-hooks that keep configs in sync.

---

## Development Setup

### Prerequisites
Install [Rokit](https://github.com/rojo-rbx/rokit), which manages all pinned toolchain binaries in `rokit.toml` (including Lute and StyLua).

```bash
git clone https://github.com/movloat/sherpa.git
cd sherpa

# Install pinned Lute and StyLua versions
rokit install

# Generate Lute runtime typedefs
lute setup
```

### Building from Source
Compile Sherpa into a standalone executable:

```bash
lute compile src/main.luau --output build/sherpa
```

### Vendored Dependencies
`@batteries/toml`, `@batteries/cli`, `@batteries/richterm`, and `@batteries/collections/deque` are vendored from the Lute repository under `vendor/batteries/` because Lute `1.0.1` does not expose them at runtime. See [vendor/NOTICE.md](vendor/NOTICE.md) for snapshot details and re-sync instructions.

---

## Quality Gates

Every pull request must pass all checks before merge:

```bash
lute check src tests      # Static type analysis
lute lint src tests       # Lute linter rules
stylua --check src tests  # Code formatting (run `stylua src tests` to fix)
lute run tests/run.luau   # Test suite
lute compile src/main.luau --output build/sherpa
```

---

## Code & Documentation Style

### Luau Conventions
* **Target version:** Write **Luau** (not legacy Lua) compatible with the pinned Lute runtime (`1.0.1-nightly.20261210`, embedding **Luau 0.748**). Update this note whenever the Lute pin changes.
* **Strict typing:** Strict mode is enforced globally via `.luaurc` (`"languageMode": "strict"`). Do **not** add per-file `--!strict` directives.
* **Template compatibility:** Generated project templates (`src/templates/`) target multiple runtimes (`roblox`, `lune`, `lute`) with varying syntax limits—always verify generated templates against their target runtime.
* **Actionable errors:** User-facing error messages must name the exact `section.key` or file involved and suggest the next step.

### Pull Request Guidelines
* **Focused PRs:** Keep changes scoped to one PR category and include tests under `tests/` (registered in `tests/run.luau`) for any new or modified behavior.
* **Docs & Changelog:** Update [docs/COMMANDS.md](docs/COMMANDS.md), [docs/CONFIG.md](docs/CONFIG.md), or [docs/PLUGINS.md](docs/PLUGINS.md) when user-facing behavior changes, and add an entry under `Unreleased` in [CHANGELOG.md](CHANGELOG.md). Do not bump versions or create release tags in regular PRs.
* **Commit prefixes:** Follow existing commit conventions: `feat:`, `fix:`, `docs:`, `ci:`, `test:`, and `chore:`.

---

## Security & License

* **Security:** Report suspected vulnerabilities privately to the maintainer before opening a public issue, including reproduction steps and affected versions.
* **License:** Sherpa is licensed under the [MIT License](LICENSE). Vendored Lute code is covered by [vendor/LICENSE.lute](vendor/LICENSE.lute).