# CLI Commands Reference

Every command can be run from any subdirectory inside a project—Sherpa walks up until it finds `sherpa.toml`. Commands that rely on generated files automatically synchronize `.luaurc`, Rojo projects, IDE settings, and tool pins whenever `sherpa.toml` or installed packages change.

Unknown commands and unknown `sherpa task` names include a `Did you mean ...?` hint based on a small edit-distance check over built-in commands, discovered `sherpa-*` plugins, and the project's `[tasks]`.

---

## Command Overview

| Command | Description |
| :--- | :--- |
| `sherpa init [dir]` | Scaffold a new project from a preset or interactive wizard. |
| `sherpa sync` | Regenerate configs, tool pins, runtime typedefs, and IDE files. |
| `sherpa dev` | Start dev mode (`rojo serve` + Darklua on Roblox; auto-rerun on Lune/Lute). |
| `sherpa build` | Build a project artifact using a target profile (`prod` by default). |
| `sherpa run` | Run the project entrypoint once *(Lune and Lute only)*. |
| `sherpa task [<name>]` | Run a `[tasks]` command, or list configured tasks and hooks. |
| `sherpa check` | Run formatting, static type analysis, and Lute lint gates. |
| `sherpa test` | Run the test suite using the configured runner (`lune`, `lute`, or `rocale`). |
| `sherpa ci` | Execute a strict fail-fast CI pipeline (`install` → `sync` → `check` → `test` → `build`). |
| `sherpa doctor` | Diagnose environment, tool versions, and configuration health. |
| `sherpa hooks` | Install or uninstall the Git `pre-commit` hook (`sherpa check`). |
| `sherpa add \| install \| update \| remove [pkg\|tool]` | Manage pesde packages or rokit tools and refresh derived configs. |
| `sherpa metadata` | Print normalized project configuration and paths as deterministic JSON. |
| `sherpa schema` | Print the JSON Schema for `sherpa.toml`. |
| `sherpa completions <shell>` | Print a shell completion script (`bash`, `zsh`, `fish`, or `powershell`). |
| `sherpa <name>` | Invoke an external `sherpa-<name>` plugin from `.sherpa/bin/` or `PATH`. |
| `sherpa help [command]` | Show command overview or detailed usage for a specific command. |

### Global Flags
* `--version` — Print Sherpa version and exit.
* `--help` — Print help information.
* `--no-color` — Disable ANSI color output (also respects the `NO_COLOR` environment variable).

---

## Project Setup & Sync

### `sherpa init [dir]`
Creates a new project directory (or initializes the current one) with `sherpa.toml`, source templates, `rokit.toml`, `pesde.toml`, IDE configs, and an initial Git repository if not already inside one. The generated `sherpa.toml` starts with `#:schema ./.sherpa/sherpa.schema.json`, and `sync` writes the schema file. Unless `--no-install` is given, `init` resolves the latest tool versions with one `rokit update`, records them in `[tools]`, installs them with `rokit install --no-trust-check`, and falls back to the baseline versions with a warning if Rokit is unavailable or the update fails. In interactive mode the wizard also offers to install shell completions for the detected shell; `--yes` skips that prompt and leaves the shell profile untouched.

```bash
sherpa init                         # Interactive wizard
sherpa init my-game --preset=roblox-game
sherpa init . --yes --preset=lute-app --editor=none
```

**Presets:** `roblox-game`, `roblox-plugin`, `roblox-package`, `lune-app`, `lune-package`, `lute-app`, `lute-package`.
Roblox presets default to the `rocale` test runner.

**Flags:**
* `--preset=<name>` — Select runtime, target, and default test runner.
* `--runtime=<runtime>` — Override runtime (`roblox`, `lune`, `lute`; must match preset if both are given).
* `--target=<target>` — Override target (`game`, `plugin`, `package`, `general`).
* `--test=<runner>` — Set test runner (`lune`, `lute`, `rocale`, or `none`). Roblox presets default to `rocale`; selecting `rocale` adds a commented `[tool_options.rocale]` skeleton to `sherpa.toml`.
* `--editor=<editor>` — Configure IDE integration (`vscode`, `zed`, `neovim`, `none`).
* `--name=<name>` — Set `[project].name` explicitly.
* `--yes` — Skip interactive prompts and use defaults (including the shell-completion prompt).
* `--force` — Overwrite an existing `sherpa.toml`.
* `--no-install` — Skip latest-version resolution and `rokit install --no-trust-check` after scaffolding.

---

### `sherpa sync`
Synchronizes all derived files from `sherpa.toml`: updates `.luaurc` (aliases, runtime typedefs, strict mode), `stylua.toml`, `.sherpa/sherpa.schema.json`, Darklua profiles, Rojo project trees, `.gitignore`, `rokit.toml` pins, `pesde.toml`, Roblox `globalTypes.d.luau`, and `.vscode/*` settings. For VS Code it merges the Even Better TOML schema association (`.*sherpa\.toml` → `.sherpa/sherpa.schema.json`) into `.vscode/settings.json` without removing existing user associations and recommends `tamasfe.even-better-toml` in `.vscode/extensions.json`. With `editor.nesting = true` (the default), VS Code nests `rokit.toml`, `.gitignore` and `sourcemap.json` under `sherpa.toml` and sets `files.exclude` for `.vscode` and `.sherpa`, so those folders are hidden from the Explorer and search while remaining readable by VS Code, extensions and tools.

```bash
sherpa sync
sherpa sync --force-rojo
```

**Flags:**
* `--force-rojo` — Overwrite `default.project.json` even if it already exists.

---

## Development & Building

### `sherpa dev [--profile=<name>]`
Starts a serialized, race-free watch loop over `src/`, `sherpa.toml`, `default.project.json`, and watched task globs (80 ms debounce). Runs `[hooks].pre_build` on startup.

* **Roblox:** Generates `sourcemap.json`, compiles through Darklua into `.sherpa/dist-dev`, and starts `rojo serve` on `[tool_options.rojo].port`. Re-runs `rojo sourcemap` and Darklua cleanly on file changes.
* **Lune / Lute:** Runs the entrypoint immediately and restarts it whenever source files change.

```bash
sherpa dev
sherpa dev --profile=staging
```

**Flags:**
* `--profile=<name>` — Use a specific build profile (defaults to `dev`).
* `--dev` — Legacy alias for `--profile=dev`.

*(Note: `[hooks].post_build` does not run during `sherpa dev`.)*

---

### `sherpa build [--profile=<name>]`
Executes a one-shot build using the selected profile (`prod` by default), wrapped by `[hooks].pre_build` and `[hooks].post_build`.

* **Roblox:** Processes `src/` with Darklua into `.sherpa/dist` and builds the target `.rbxl`/`.rbxm` file via `rojo build` if `output` is configured.
* **Lune / Lute:** Compiles `[project].entry` into a standalone executable via `lune build` or `lute compile` when `output` is set.

```bash
sherpa build
sherpa build --profile=staging
sherpa build --dev
```

**Flags:**
* `--profile=<name>` — Select `dev`, `prod`, or any custom `[build.profiles.<name>]`.
* `--dev` — Alias for `--profile=dev`.

---

### `sherpa run [-- args...]`
*(Lune and Lute only)* Executes `[project].entry` once via `lune run` or `lute run`. Arguments after `--` are forwarded verbatim to your script.

```bash
sherpa run -- --port 8080 --verbose
```

---

### `sherpa task [<name>] [-- args...]`
Lists all configured `[tasks]` and `[hooks]` when called without arguments, or executes a named task from the project root via the platform shell (`sh -c` on Unix, `cmd /c` on Windows).

```bash
sherpa task                         # List all tasks and bound hooks
sherpa task gen -- --watch
```

---

## Quality, Testing & CI

### `sherpa check`
Runs static quality gates after executing `[hooks].pre_check` (and updating `sourcemap.json` on Roblox if missing):
1. `stylua --check` *(when `[check].format = true`)*
2. `luau-lsp analyze` *(configured for your runtime, sourcemap, and global types)*
3. `lute check` & `lute lint` *(on Lute runtime when `[check].lute = true`)*

All checks run together; exits with code `1` if any gate fails.

```bash
sherpa check
```

---

### `sherpa test [-- args...]`
Runs `[hooks].pre_test` and invokes the test runner configured in `[test]` with inherited stdio, forwarding any trailing arguments after `--`.

```bash
sherpa test
sherpa test -- --filter="combat"
```

* **`lune`:** Runs `lune run <entrypoint> [args...]`.
* **`lute`:** Runs `lute <entrypoint> [args...]`.
* **`rocale`:** Runs `rocale-cli run --script <entrypoint>` with `[tool_options.rocale]` options. Requires `ROBLOX_API_KEY` in the environment (or `--apiKey <key>` passed after `--`).

---

### `sherpa ci`
Runs a strict, fail-fast pipeline suitable for continuous integration, exiting immediately on the first non-zero status code:

1. `pesde install --locked` *(or `pesde install` if no lockfile exists)*
2. `sherpa sync`
3. `sherpa check`
4. `sherpa test` *(if `[test]` is configured)*
5. `sherpa build` *(using the `prod` profile)*

```bash
sherpa ci
```

---

## Tooling, Diagnostics & Extensions

### `sherpa add | install | update | remove [pkg|tool] [args...]`
Manages dependencies through `pesde` (`pkg`) or tools through `rokit` (`tool`) with full TTY support. The selector defaults to `pkg`, so old commands such as `sherpa add <name>` keep working; `sherpa upgrade` is a deprecated alias for `sherpa update`.

```bash
sherpa add pkg pesde/luau_signal      # pesde add
sherpa add tool rojo-rbx/rojo@7.7.1   # rokit add
sherpa install pkg                    # pesde install
sherpa install tool                   # rokit install --no-trust-check
sherpa update pkg                     # pesde update
sherpa update tool                    # rokit update
sherpa remove pkg luau_signal         # pesde remove <alias>
sherpa remove tool rojo               # remove the pin from [tools]/rokit.toml
```

Tool pins in `rokit.toml`/`[tools]` require an exact version (`owner/name@1.2.3`). `sherpa add tool owner/name` without a version calls `rokit add`, which resolves the latest release and writes the exact version into `[tools]`.

For `pkg`, on success Sherpa refreshes `.luaurc` package aliases, links `roblox_packages` / `roblox_server_packages` into `default.project.json`, regenerates `sourcemap.json`, and mirrors `add`/`remove` results into the `[packages]` block. For `tool`, `add`/`update` capture the resulting pins into `[tools]`; `remove` deletes the pin from `[tools]` and `rokit.toml` without deleting the installed binary.

---

### `sherpa doctor [--fix]`
Inspects your project and environment: checks `sherpa.toml` syntax, `git`, pinned Rokit tools, `pesde` on `PATH`, the Rojo Studio plugin *(Roblox)*, test runner configuration, `.luaurc`, typedefs, and `.sherpa/state.json` freshness.

```bash
sherpa doctor
sherpa doctor --fix
```

**Flags:**
* `--fix` — Runs `rokit install --no-trust-check` and `sherpa sync` before running diagnostics.

---

### `sherpa hooks install | uninstall`
Safely adds or removes a `# >>> sherpa hook >>>` block inside `.git/hooks/pre-commit` that runs `sherpa check`, preserving any existing hook logic.

```bash
sherpa hooks install
sherpa hooks uninstall
```

---

### `sherpa metadata [--format-version=1]`
Outputs the normalized project configuration (with defaults and profile inheritance resolved), raw `[plugins.<name>]` tables, and absolute project paths as deterministic JSON.

```bash
sherpa metadata --format-version=1
```

---

### `sherpa schema`
Prints the complete JSON Schema (Draft-07) for `sherpa.toml` to stdout: `[project]`, `[aliases]`, `[editor]`, `[build.*]` and named profiles, `[check]`, `[tasks]`, `[hooks]`, `[test]`, `[tools]`, `[tool_options.*]`, `[packages.*]` and `[plugins.*]`. The same schema is written to `.sherpa/sherpa.schema.json` by `sherpa sync`; new projects reference it with the `#:schema` directive, and Taplo / Even Better TOML use it for completion and validation.

```bash
sherpa schema > schemas/sherpa.toml.schema.json
```

---

### `sherpa completions <shell>`
Prints a ready-to-use completion script for `bash`, `zsh`, `fish`, or `powershell` to stdout. The scripts complete all built-in commands and flags, `pkg`/`tool` selectors for the dependency commands, presets, runtimes, targets and test runners, and query the current project for `[tasks]` names (`sherpa task <Tab>`) and build profile names (`sherpa build --profile=<Tab>`).

The interactive `sherpa init` wizard can install the completion script for the shell that launched it. It walks the process tree to the actual shell (skipping launchers such as Rokit's generic shim), falls back to `$SHELL`, writes the script under `$XDG_CONFIG_HOME/sherpa/completions/` (or `~/.config/sherpa/completions/`), and adds one marked loader block to the shell profile:

* **bash:** `~/.config/sherpa/completions/sherpa.bash`, loaded by `~/.bashrc` (or an existing bash startup file).
* **zsh:** `~/.config/sherpa/completions/sherpa.zsh`, loaded by `$ZDOTDIR/.zshrc` or `~/.zshrc`.
* **fish:** `~/.config/fish/completions/sherpa.fish`, auto-loaded by fish with no profile edit.
* **PowerShell:** `~/.config/sherpa/completions/sherpa.ps1`, loaded by `$PROFILE`.

Re-running the installation updates the script in place and replaces the marked block instead of adding duplicates. The `--yes` flag skips the wizard prompt, so non-interactive runs never edit your shell profile. The manual installation commands remain available for custom setups:

```bash
# Zsh
sherpa completions zsh > ~/.zsh/completions/_sherpa

# Bash
sherpa completions bash > ~/.local/share/bash-completion/completions/sherpa

# Fish
sherpa completions fish > ~/.config/fish/completions/sherpa.fish

# PowerShell
sherpa completions powershell >> $PROFILE
```

The scripts use the lightweight `sherpa completions --candidates=tasks|profiles` helper for project-aware candidates, so completion stays in sync with the active `sherpa.toml`.

---

### `sherpa <name> [args...]`
Executes an external `sherpa-<name>` plugin binary found in `.sherpa/bin/` or `PATH`, injecting `SHERPA_*` project environment variables. See [Plugins & External Subcommands](PLUGINS.md) for the full extension contract.

---

## Managed Tool Versions

Sherpa pins the required subset of tools per preset in `[tools]`/`rokit.toml` (`pesde` is resolved from `PATH`):

| Tool | Role | Pinned Version |
| :--- | :--- | :--- |
| **Lute** | Runtime, `lute check`/`lint`, `lute setup`, `lute compile` | `1.0.1-nightly.20261210` |
| **Lune** | Runtime, `lune run`, `lune setup`, `lune build` | `0.10.5` |
| **Rojo** | `rojo serve`, `rojo build`, `rojo sourcemap` | `7.7.1` |
| **darklua** | Require conversion, constant folding, minification | `0.19.0` |
| **StyLua** | Code formatting and `stylua --check` gate | `2.6.0` |
| **luau-lsp** | Static type analysis and Roblox global typedefs | `1.70.1` |
| **rocale-cli** | Roblox Open Cloud test runner | `0.1.3` |
| **rokit** | Toolchain version manager | `1.2.0` *(PATH)* |
| **pesde** | Package manager | `0.7.6` *(PATH)* |
