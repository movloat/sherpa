# `sherpa.toml` Configuration Reference

`sherpa.toml` is the single source of truth for a Sherpa project. Everything else (`.luaurc`, `stylua.toml`, `rokit.toml`, `pesde.toml`, Rojo/Darklua configs, VS Code settings) is derived from it automatically when you run `sherpa sync` or any build/check command.

* Omitted keys automatically receive the defaults documented below.
* Unknown sections and keys are ignored, except inside `[plugins.<name>]` where Sherpa preserves your raw TOML table verbatim.
* Validation errors report the exact `section.key` path.

---

## Quick Example

```toml
[project]
name = "demo"
runtime = "roblox"          # "roblox" | "lune" | "lute"
target = "game"             # roblox: game|plugin|package; lune/lute: general|package
src = "src"
entry = "src/main.luau"

[aliases]
shared = "src/shared"
server = "src/server"

[editor]
type = "vscode"             # "vscode" | "zed" | "neovim" | "none"
nesting = true
extensions = true
tasks = true

[build.dev]
sourcemap = true

[build.prod]
minify = true
inline_constants = true
output = "build/game.rbxl"
define = { DEV = false }

[build.profiles.staging]
inherits = "prod"
output = "build/staging.rbxl"
define = { DEV = true, ANALYTICS = false }

[tasks]
gen = { cmd = "lute run scripts/gen_types.luau", watch = ["data/**/*.json"] }

[hooks]
pre_build = ["gen"]

[test]
runner = "lute"             # "lune" | "lute" | "rocale"
entrypoint = "tests/run.luau"

[check]
strict = true
format = true
lute = true

[tools.stylua]
column_width = 120

[tools.darklua]
extra_rules = [{ rule = "remove_comments" }]

[tools.rojo]
port = 34872

[plugins.deploy]
universe_id = 123456789
place_id = 987654321
```

---

## `[project]`

Defines the core project identity, target runtime, and directory layout.

| Key | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `name` | string | **required** | Project name. Trimmed; cannot be empty or contain control characters. Automatically slugified for `pesde.toml` (`My Game` → `my_game/my_game`). |
| `runtime` | `"roblox"` \| `"lune"` \| `"lute"` | **required** | Target Luau runtime and build pipeline. |
| `target` | `"game"` \| `"plugin"` \| `"package"` \| `"general"` | per runtime | Project shape (see compatibility table below). |
| `src` | string | `"src"` | Source directory relative to the project root. |
| `entry` | string | per target | Entrypoint path relative to root (`src/init.luau` for packages, `src/main.server.luau` for Roblox games/plugins, `src/main.luau` for Lune/Lute apps). |

### Runtime & Target Compatibility

| Runtime | Allowed Targets | Pipeline Behavior |
| :--- | :--- | :--- |
| **`roblox`** | `game`, `plugin`, `package` | Rojo (`sourcemap`, `serve`, `build`), Darklua (`convert_require` into DataModel), `globalTypes.d.luau`. |
| **`lune`** | `general`, `package` | Direct execution via `lune run`, `.luaurc` aliases, optional `lune build` binary output. |
| **`lute`** | `general`, `package` | Native execution via `lute`, `.luaurc` aliases, `lute check`/`lint`, `lute compile` binary output. |

---

## `[aliases]`

Maps short names to project paths for `require("@name/...")`.

```toml
[aliases]
shared = "src/shared"
server = "src/server"
```

* Leading `@` characters in keys are stripped automatically.
* Paths are normalized to `./...` with forward slashes in `.luaurc`.
* On **Roblox**, Darklua rewrites these aliases into DataModel instance lookups. On **Lune** and **Lute**, the runtime resolves them directly from `.luaurc`.

---

## `[editor]`

Controls IDE integration generated during `sherpa sync`.

| Key | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `type` | `"vscode"` \| `"zed"` \| `"neovim"` \| `"none"` | `"none"` | Target editor. VS Code is fully supported; Zed and Neovim are accepted with a warning until a future release. |
| `nesting` | boolean | `true` | Merges `explorer.fileNesting` rules into `.vscode/settings.json` to collapse generated files under `sherpa.toml`. |
| `extensions` | boolean | `true` | Generates `.vscode/extensions.json` with recommended Luau/Roblox extensions. |
| `tasks` | boolean | `true` | Generates `.vscode/tasks.json` (`sherpa: dev`, `build`, `check`, and `test` when configured). |

---

## `[build.dev]`, `[build.prod]`, and `[build.profiles.<name>]`

Build profiles control Darklua transformations, global constants, and output artifacts. `dev` and `prod` are built-in profiles; custom profiles live under `[build.profiles.<name>]`.

| Key | Type | `dev` Default | `prod` Default | Description |
| :--- | :--- | :--- | :--- | :--- |
| `minify` | boolean | `false` | `true` | Enable Darklua minification rules *(Roblox only)*. |
| `inline_constants` | boolean | `false` | `true` | Enable Darklua constant-folding rules *(Roblox only)*. |
| `sourcemap` | boolean | `true` | `false` | Refresh `sourcemap.json` at `sherpa dev` cold start (missing sourcemaps are always generated). |
| `define` | table of scalars | `{}` | `{}` | Global constants injected by Darklua. Child profiles merge over their parent's `define` table. |
| `output` | string? | unset | unset | Output artifact path for `sherpa build` (`rojo build`, `lune build`, or `lute compile`). |

### Profile Inheritance

Custom profiles accept an `inherits` key pointing to `"prod"` (default), `"dev"`, or another custom profile (circular inheritance is a config error):

```toml
[build.prod]
minify = true
inline_constants = true
output = "build/game.rbxl"
define = { DEV = false, ANALYTICS = true }

[build.profiles.staging]
inherits = "prod"
output = "build/staging.rbxl"
define = { DEV = true, ANALYTICS = false }
```

Every profile generates its own `.sherpa/darklua.<profile>.json` on `sync`. Select a profile at build time via `sherpa build --profile=staging`.

---

## `[tasks]` & `[hooks]`

Define project-specific shell commands and bind them to build/check lifecycles or file watchers.

```toml
[tasks]
assets = "asphalt sync"
gen = { cmd = "lute run scripts/gen_types.luau", watch = ["data/**/*.json"] }

[hooks]
pre_build = ["gen"]
```

### Task Rules
* **Formats:** String shorthand (`name = "cmd"`) or table form (`name = { cmd = "...", watch = ["glob"] }`).
* **Naming:** Allowed characters are letters, digits, `_`, `-`, and `.`.
* **Watched tasks:** Inside `sherpa dev`, tasks with `watch` globs (`*`, `?`, `**`) automatically watch matching directories and run before rebuilding the affected change batch.
* **Arguments:** Running `sherpa task <name> -- <args...>` forwards arguments to the platform shell (`sh -c` on Unix, `cmd /c` on Windows).

### Lifecycle Hooks
Only four hook lists are supported under `[hooks]`, each referencing task names declared in `[tasks]`:

| Hook | When It Runs |
| :--- | :--- |
| `pre_build` | Before `sherpa build` and at `sherpa dev` cold start. |
| `post_build` | After `sherpa build` completes (its exit code becomes the command's exit code). |
| `pre_check` | Before `sherpa check`. |
| `pre_test` | Before `sherpa test`. |

Hooks execute sequentially and abort immediately on the first non-zero exit code.

---

## `[test]`

Configures the test runner invoked by `sherpa test`.

| Key | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `runner` | `"lune"` \| `"lute"` \| `"rocale"` | **required** | Test runner binary. `rocale` is valid only when `runtime = "roblox"`. |
| `entrypoint` | string | **required** | Path to the test runner script. |

Sherpa automatically pins the selected runner in `rokit.toml` if it differs from the project's primary runtime.

---

## `[check]`

Configures static analysis and formatting gates for `sherpa check`.

| Key | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `strict` | boolean | `true` | Writes `"languageMode": "strict"` into `.luaurc`. |
| `format` | boolean | `true` | Runs `stylua --check` during `sherpa check`. |
| `lute` | boolean | `true` | Runs `lute check` and `lute lint` during `sherpa check` *(Lute runtime only)*. |

---

## `[tools.*]` Overrides

Escape hatches to customize the underlying CLI tools managed by Sherpa.

### `[tools.stylua]`
Merged over Sherpa's default `stylua.toml`:

| Key | Type | Default |
| :--- | :--- | :--- |
| `column_width` | number | `120` |
| `line_endings` | string | `"Unix"` |
| `indent_type` | string | `"Tabs"` |
| `indent_width` | number | `4` |
| `quote_style` | string | `"AutoPreferDouble"` |
| `call_parentheses` | string | `"Always"` |
| `collapse_simple_statement` | string | `"Never"` |

### `[tools.darklua]`
* `extra_rules` (array): Appended to every generated Darklua profile after Sherpa's built-in rules.

### `[tools.rojo]`
* `port` (number, default `34872`): Port passed to `rojo serve --port` during `sherpa dev`.

### `[tools.rocale]`
Open Cloud settings for `sherpa test` when `[test].runner = "rocale"` (invalid with any other runner):

| Key | Type | Default | Maps to `rocale-cli` Flag |
| :--- | :--- | :--- | :--- |
| `universe_id` | positive integer | **required** | `--universeId` |
| `place_id` | positive integer | **required** | `--placeId` |
| `load_project` | string | unset | `--load.project` |
| `load_place` | string | unset | `--load.place` |
| `load_version` | non-negative integer | unset | `--load.version` |
| `output` | string | unset | `--output` |
| `timeout` | positive number | unset | `--timeout` |
| `poll_interval` | positive number | unset | `--pollInterval` |
| `lua_globals` | table of scalars | `{}` | `--lua.globals` (`key=value`, comma-separated) |
| `binary_output` | string | unset | `--binaryOutput` |
| `verbose` | boolean | `false` | `--verbose` |

> **Security:** Never store `ROBLOX_API_KEY` in `sherpa.toml`. Set it as an environment variable or pass `--apiKey <key>` via `sherpa test -- --apiKey <key>`.

---

## `[plugins.<name>]`

Arbitrary TOML tables reserved for external `sherpa-<name>` plugins. Sherpa does not validate their schema; it passes the table as JSON via `SHERPA_PLUGIN_CONFIG` and exposes it under `plugins` in `sherpa metadata`. See [docs/PLUGINS.md](PLUGINS.md).

---

## Presets & Managed Files

### `sherpa init` Presets
| Preset | `runtime` | `target` | Default Aliases | Default Test Runner | `rokit.toml` Pins |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `roblox-game` | `roblox` | `game` | `shared`, `server`, `client` | `lute` | `stylua`, `luau-lsp`, `rojo`, `darklua`, `lute` |
| `roblox-plugin` | `roblox` | `plugin` | `shared` | `lute` | `stylua`, `luau-lsp`, `rojo`, `darklua`, `lute` |
| `roblox-package` | `roblox` | `package` | `shared` | `lute` | `stylua`, `luau-lsp`, `rojo`, `darklua`, `lute` |
| `lune-app` | `lune` | `general` | none | `lune` | `stylua`, `luau-lsp`, `lune` |
| `lune-package` | `lune` | `package` | none | `lune` | `stylua`, `luau-lsp`, `lune` |
| `lute-app` | `lute` | `general` | none | `lute` | `stylua`, `luau-lsp`, `lute` |
| `lute-package` | `lute` | `package` | none | `lute` | `stylua`, `luau-lsp`, `lute` |

*(Note: `pesde` is never pinned in `rokit.toml`; Sherpa expects it on your `PATH`.)*

### Files Managed by Sherpa
Do not manually edit files generated by Sherpa—they are overwritten whenever `sherpa.toml` or installed packages change:

* **Project root:** `.luaurc`, `stylua.toml`, `default.project.json` *(generated once if missing; package folders are auto-linked)*, `rokit.toml` *(regenerated if `# sherpa-managed` is present; otherwise only missing pins are appended)*, `pesde.toml` *(generated if missing)*, `sourcemap.json`, and the `# sherpa` block in `.gitignore`.
* **`.sherpa/` (git-ignored):** `build.project.json`, `dev.project.json`, `darklua.<profile>.json`, `globalTypes.d.luau`, `typedefs/`, `dist/`, `dist-dev/`, and `state.json`.
* **`.vscode/`:** `settings.json`, `extensions.json`, and `tasks.json` (when `editor.type = "vscode"`).