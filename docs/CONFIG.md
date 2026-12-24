# `sherpa.toml` Configuration Reference

`sherpa.toml` is the single source of truth for a Sherpa project. Everything else (`.luaurc`, `stylua.toml`, `rokit.toml`, `pesde.toml`, Rojo/Darklua configs, VS Code settings) is derived from it automatically when you run `sherpa sync` or any build/check command.

* Omitted keys automatically receive the defaults documented below.
* Unknown sections and keys are ignored, except inside `[plugins.<name>]` where Sherpa preserves your raw TOML table verbatim.
* Validation errors report the exact `section.key` path.

---

## Quick Example

```toml
#:schema ./.sherpa/sherpa.schema.json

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

[tools]
stylua = "JohnnyMorganz/stylua@2.6.0"
rojo = "rojo-rbx/rojo@7.7.1"
luau-lsp = "JohnnyMorganz/luau-lsp@1.70.1"
darklua = "seaofvoices/darklua@0.19.0"
lute = "luau-lang/lute@1.0.1-nightly.20261210"

[tool_options.stylua]
column_width = 120

[tool_options.darklua]
extra_rules = [{ rule = "remove_comments" }]

[tool_options.rojo]
port = 34872

[packages.dependencies]
signal = { name = "acme/signal", version = "^1.0.0" }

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
| `nesting` | boolean | `true` | Merges `explorer.fileNesting` and `files.exclude` rules into `.vscode/settings.json`: collapses generated files under `sherpa.toml` and hides `.vscode` and `.sherpa` in the Explorer. |
| `extensions` | boolean | `true` | Generates `.vscode/extensions.json` with recommended Luau/Roblox extensions and `tamasfe.even-better-toml`. |
| `tasks` | boolean | `true` | Generates `.vscode/tasks.json` (`sherpa: dev`, `build`, `check`, and `test` when configured). |

When `editor.type = "vscode"`, `sherpa sync` also merges the Even Better TOML schema association into `.vscode/settings.json` while preserving existing associations:

```json
{
  "evenBetterToml.schema.associations": {
    ".*sherpa\\.toml": ".sherpa/sherpa.schema.json"
  }
}
```

Taplo and Even Better TOML also honor the `#:schema ./.sherpa/sherpa.schema.json` directive that `sherpa init` writes at the top of new manifests, so schema autocomplete and validation work even when VS Code is not configured as the editor. `sherpa schema` prints the same JSON Schema to stdout.

When `editor.nesting = true`, `sherpa sync` adds `pesde.toml`, `pesde.lock`, `rokit.toml`, `.luaurc`, `.gitignore`, `stylua.toml`, `default.project.json` and `sourcemap.json` to the `sherpa.toml` file-nesting group, and adds `files.exclude` entries for `.vscode` and `.sherpa`. Existing nesting patterns and exclusions are preserved. These settings affect the Explorer and search presentation only: they do not move or delete files, VS Code still loads `.vscode/settings.json`, and extensions and tools that open a file by path (such as `luau-lsp` reading `.sherpa/globalTypes.d.luau`) keep working. Set `nesting = false` to keep both folders visible and leave the related settings untouched.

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

## `[tools]` Tool Pins

`[tools]` is the single source of truth for `rokit.toml` pins. Each key is a tool name and each value is a Rokit tool specification string:

```toml
[tools]
stylua = "JohnnyMorganz/stylua@2.6.0"
rojo = "rojo-rbx/rojo@7.7.1"
luau-lsp = "JohnnyMorganz/luau-lsp@1.70.1"
darklua = "seaofvoices/darklua@0.19.0"
rocale-cli = "Roblox/rocale-cli@0.1.3"
```

* When `[tools]` is **absent**, `sherpa sync` derives the preset defaults (core tools, runtime tools and the selected test runner).
* When `[tools]` is **present**, its scalar keys are the complete explicit pin list: `sherpa sync` generates `rokit.toml` from them, including custom tools not built into Sherpa.
* `sherpa init` seeds `rokit.toml` with baseline pins, runs `rokit update` to resolve the latest releases, and writes the resolved exact versions into `[tools]`. With `--no-install` (or if Rokit is missing or `rokit update` fails), the baseline defaults remain in effect.
* `sherpa add|update|remove tool` edits this block.
* An empty `[tools]` table means "no tools pinned".
* Values must include an exact version (`owner/repo@1.2.3`): Rokit rejects versionless specs in
  `rokit.toml`. `sherpa add tool owner/repo` without a version delegates to `rokit add`, which
  resolves the latest release and records that exact version in `[tools]`.
* Legacy `[tools.<option>]` option tables are still accepted; `sherpa add/remove/update tool` migrates them to `[tool_options.<option>]`.

---

## `[tool_options.*]` Overrides

Escape hatches to customize the underlying CLI tools managed by Sherpa.

### `[tool_options.stylua]`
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

### `[tool_options.darklua]`
* `extra_rules` (array): Appended to every generated Darklua profile after Sherpa's built-in rules.

### `[tool_options.rojo]`
* `port` (number, default `34872`): Port passed to `rojo serve --port` during `sherpa dev`.

### `[tool_options.rocale]`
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

## `[packages]` Packages

`[packages]` is the declarative source for `pesde.toml` dependencies:

```toml
[packages.dependencies]
signal = { name = "acme/signal", version = "^1.0.0" }

[packages.dev_dependencies]
testkit = { name = "acme/testkit", version = "^2.0.0" }

[packages.peer_dependencies]
shared = { name = "acme/shared", version = "^1.0.0" }

[packages.indices]
acme = "https://github.com/acme/pesde-index"
```

* Dependency values use the same specifier tables as `pesde.toml` (`name`/`version`, `wally`, `repo`/`rev`, `workspace`, or `path`).
* Flat aliases under `[packages]` are shorthand for `[packages.dependencies]`:

```toml
[packages]
signal = { name = "acme/signal", version = "^1.0.0" }
```

* When `[packages]` is present, `sherpa sync` rewrites the `[dependencies]`, `[dev_dependencies]`, `[peer_dependencies]` and `[indices]` sections of `pesde.toml` from it while preserving unrelated manifest sections (`name`, `version`, `target`, scripts, overrides, patches, comments).
* When `[packages]` is absent, `pesde.toml` remains the dependency source (the legacy behaviour). Once `sherpa add/remove pkg` runs, Sherpa mirrors the resulting dependencies into `[packages]`.

---

## `[plugins.<name>]`

Arbitrary TOML tables reserved for external `sherpa-<name>` plugins. Sherpa does not validate their schema; it passes the table as JSON via `SHERPA_PLUGIN_CONFIG` and exposes it under `plugins` in `sherpa metadata`. See [docs/PLUGINS.md](PLUGINS.md).

---

## Presets & Managed Files

### `sherpa init` Presets
| Preset | `runtime` | `target` | Default Aliases | Default Test Runner | `rokit.toml` Pins |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `roblox-game` | `roblox` | `game` | `shared`, `server`, `client` | `rocale` | `stylua`, `luau-lsp`, `rojo`, `darklua`, `rocale-cli` |
| `roblox-plugin` | `roblox` | `plugin` | `shared` | `rocale` | `stylua`, `luau-lsp`, `rojo`, `darklua`, `rocale-cli` |
| `roblox-package` | `roblox` | `package` | `shared` | `rocale` | `stylua`, `luau-lsp`, `rojo`, `darklua`, `rocale-cli` |
| `lune-app` | `lune` | `general` | none | `lune` | `stylua`, `luau-lsp`, `lune` |
| `lune-package` | `lune` | `package` | none | `lune` | `stylua`, `luau-lsp`, `lune` |
| `lute-app` | `lute` | `general` | none | `lute` | `stylua`, `luau-lsp`, `lute` |
| `lute-package` | `lute` | `package` | none | `lute` | `stylua`, `luau-lsp`, `lute` |

Roblox presets write `[test] runner = "rocale"` plus a commented `[tool_options.rocale]` skeleton; fill in `universe_id`, `place_id` and set `ROBLOX_API_KEY` before running `sherpa test`. Use `--test=lute|lune|none` to pick another runner.

*(Note: `pesde` is never pinned in `rokit.toml`; Sherpa expects it on your `PATH`.)*

### Files Managed by Sherpa
Do not manually edit files generated by Sherpa—they are overwritten whenever `sherpa.toml` or installed packages change:

* **Project root:** `.luaurc`, `stylua.toml`, `default.project.json` *(generated once if missing; package folders are auto-linked)*, `rokit.toml` *(regenerated if `# sherpa-managed` is present; otherwise only missing pins are appended)*, `pesde.toml` *(generated if missing)*, `sourcemap.json`, and the `# sherpa` block in `.gitignore`.
* **`.sherpa/` (git-ignored):** `build.project.json`, `dev.project.json`, `darklua.<profile>.json`, `globalTypes.d.luau`, `sherpa.schema.json`, `typedefs/`, `dist/`, `dist-dev/`, and `state.json`.
* **`.vscode/`:** `settings.json` (including `evenBetterToml.schema.associations`), `extensions.json` (including `tamasfe.even-better-toml`), and `tasks.json` (when `editor.type = "vscode"`).
