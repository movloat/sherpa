# `sherpa.toml` reference

`sherpa.toml` is the single source of truth for a sherpa project. It is read from the project root;
everything else (`.luaurc`, `stylua.toml`, `rokit.toml`, `pesde.toml`, Rojo/darklua projects, VS Code
files, `.sherpa/state.json`) is derived from it by `sherpa sync` or by the command that needs it.

The file is parsed into a normalized shape, so omitted keys get the defaults listed below. Unknown
sections and unknown keys are ignored; validation errors name the exact `section.key`.
`[plugins.<name>]` is the exception: sherpa preserves its contents and does not validate the schema
inside the table.

```toml
[project]
name = "demo"
runtime = "roblox"          # roblox | lune | lute
target = "game"             # roblox: game | plugin | package; lune/lute: general | package
src = "src"
entry = "src/main.luau"

[aliases]
shared = "src/shared"
server = "src/server"

[editor]
type = "vscode"             # vscode | zed | neovim | none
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
runner = "lute"             # lune | lute | rocale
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

## `[project]`

| Key | Type | Default | Meaning |
| :--- | :--- | :--- | :--- |
| `name` | string | required | Project name. Trimmed; must be non-empty and must not contain control characters. Slugified into the pesde package name (`My Game` -> `my_game/my_game`). |
| `runtime` | `roblox` \| `lune` \| `lute` | required | Toolchain and pipeline selection. |
| `target` | `game` \| `plugin` \| `package` \| `general` | per runtime | Project shape. `roblox` allows `game`, `plugin`, `package`; `lune` and `lute` allow `general`, `package`. |
| `src` | string | `src` | Source directory relative to the project root. |
| `entry` | string | `src/init.luau` for packages, `src/main.luau` for Lune/Lute apps, `src/main.server.luau` for Roblox | Entrypoint used by `run`, `dev`, `build` (`lune build` / `lute compile`) and `pesde.toml`'s `bin`. Must be relative. |

An incompatible `runtime`/`target` pair is a config error listing the allowed targets.

## `[aliases]`

`name = "path"` entries become `.luaurc` aliases used through `require("@name/...")`. A leading `@`
in the key is stripped. Paths are normalized to `./...` with forward slashes. For `roblox`, darklua
converts those aliases into Roblox instance lookups; for `lune` and `lute`, the runtime resolves them
from `.luaurc`.

## `[editor]`

| Key | Type | Default | Meaning |
| :--- | :--- | :--- | :--- |
| `type` | `vscode` \| `zed` \| `neovim` \| `none` | `none` | Editor integration. VS Code is fully implemented; Zed/Neovim are accepted and warn until a later release. |
| `nesting` | boolean | `true` | `explorer.fileNesting` entries in `.vscode/settings.json` (merged with existing patterns). |
| `extensions` | boolean | `true` | Write `.vscode/extensions.json` recommendations. |
| `tasks` | boolean | `true` | Write `.vscode/tasks.json` tasks (`sherpa: dev`, `build`, `check`, and `test` when configured). |

## `[build.dev]`, `[build.prod]`, `[build.profiles.<name>]`

All three forms normalize to the same shape:

| Key | Type | `dev` default | `prod` default | Meaning |
| :--- | :--- | :--- | :--- | :--- |
| `minify` | boolean | `false` | `true` | darklua minification rules (Roblox pipeline). |
| `inline_constants` | boolean | `false` | `true` | darklua constant-folding rules (Roblox pipeline). |
| `sourcemap` | boolean | `true` | `false` | Whether the dev loop refreshes `sourcemap.json` at cold start. A missing sourcemap is always generated. |
| `define` | table of scalars | `{}` | `{}` | Global values injected by darklua. A profile's table merges over its parent. |
| `output` | string? | unset | unset | Artifact produced by `sherpa build`: `rojo build`, `lune build` or `lute compile` target. |

`dev` and `prod` are built-in profiles and their names are reserved. Named profiles live under
`[build.profiles.<name>]` and take:

* `inherits` — `prod` (default), `dev`, or another named profile; cycles are config errors;
* any of the five profile keys above, overlaid on the resolved parent.

Example:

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

Every profile gets its own `.sherpa/darklua.<profile>.json` on `sync`. `sherpa build --profile=<name>`
resolves that profile and builds its `output`; `--dev` is the legacy alias for `--profile=dev`.
Minification and define injection apply to the Roblox pipeline only; Lune and Lute compilers receive
the sources directly.

## `[tasks]`

A task is a command line run through the platform shell from the project root:

```toml
[tasks]
assets = "asphalt sync"
gen = { cmd = "lute run scripts/gen_types.luau", watch = ["data/**/*.json"] }
```

* String form: a command, no watch globs.
* Table form: `cmd` (required) and `watch` (array of globs).
* Task names may contain letters, digits, `_`, `-` and `.`; an empty command is a config error.
* `sherpa task <name> -- <args...>` appends forwarded arguments, quoting each when it contains
  anything outside `[%w%-%._/:=@%+]`.
* Watched tasks run inside `sherpa dev` before the rebuild of the batch that touched their files.
  Glob syntax: `*` within a segment, `?` and `**` for any depth. The directories of the globs join the
  watcher automatically.
* Without `watch`, a task runs only through `sherpa task` or a hook.

## `[hooks]`

Exactly four lists are supported: `pre_build`, `post_build`, `pre_check`, `pre_test`. Each entry names
a task declared in `[tasks]`; unknown hook names and unknown task names are config errors. Tasks run
in declaration order and stop at the first non-zero exit code, which becomes the command's exit code.

* `pre_build` / `post_build` around `sherpa build`.
* `pre_build` at the `sherpa dev` cold start.
* `pre_check` around `sherpa check`.
* `pre_test` around `sherpa test`.

## `[test]`

| Key | Type | Default | Meaning |
| :--- | :--- | :--- | :--- |
| `runner` | `lune` \| `lute` \| `rocale` | required when the section exists | Test runner. `rocale` is available only for `runtime = "roblox"`. |
| `entrypoint` | string | required | Test script passed to the runner. |

* `lune`: `lune run <entrypoint> [args...]`
* `lute`: `lute <entrypoint> [args...]`
* `rocale`: `rocale-cli run --script <entrypoint>` plus `[tools.rocale]` options; see below.

The selected runner is pinned in `rokit.toml` (unless it is a runtime already pinned for the project).
Everything after `sherpa test --` is appended to the runner command.

## `[check]`

| Key | Type | Default | Meaning |
| :--- | :--- | :--- | :--- |
| `strict` | boolean | `true` | Writes `"languageMode": "strict"` into the generated `.luaurc`. |
| `format` | boolean | `true` | Include the `stylua --check` step in `sherpa check`. |
| `lute` | boolean | `true` | Run `lute check` and `lute lint` in `sherpa check` (only meaningful for the `lute` runtime). |

## `[tools.stylua]`

Overrides merged over sherpa's default `stylua.toml`:

| Key | Type | Default | Value |
| :--- | :--- | :--- | :--- |
| `column_width` | number | `120` | `column_width` |
| `line_endings` | string | `"Unix"` | `line_endings` |
| `indent_type` | string | `"Tabs"` | `indent_type` |
| `indent_width` | number | `4` | `indent_width` |
| `quote_style` | string | `"AutoPreferDouble"` | `quote_style` |
| `call_parentheses` | string | `"Always"` | `call_parentheses` |
| `collapse_simple_statement` | string | `"Never"` | `collapse_simple_statement` |

## `[tools.darklua]`

`extra_rules` (array) is appended to every generated darklua profile, after sherpa's rules.

## `[tools.rojo]`

`port` (number, default `34872`) is passed to `rojo serve --port` during `sherpa dev`.

## `[tools.rocale]`

Open Cloud launch settings for `sherpa test` when `[test].runner = "rocale"`. The section is valid
only with that runner (otherwise it is a config error), and `[test].runner = "rocale"` requires the
section to exist. `sherpa init --test=rocale` adds a commented skeleton.

| Key | Type | Default | Equivalent `rocale-cli run` option |
| :--- | :--- | :--- | :--- |
| `universe_id` | positive integer | required to run tests | `--universeId` |
| `place_id` | positive integer | required to run tests | `--placeId` |
| `load_project` | string | unset | `--load.project` |
| `load_place` | string | unset | `--load.place` |
| `load_version` | non-negative integer | unset | `--load.version` |
| `output` | string | unset | `--output` |
| `timeout` | positive number | unset | `--timeout` |
| `poll_interval` | positive number | unset | `--pollInterval` |
| `lua_globals` | table of scalars | `{}` | `--lua.globals` (keys are sorted; values become `key=value`) |
| `binary_output` | string | unset | `--binaryOutput` |
| `verbose` | boolean | `false` | `--verbose` |

Only one of `load_project`, `load_place` and `load_version` may be set. `lua_globals` keys must not
contain `,` or `=`, and values must not contain `,` (the CLI format is comma-separated `key=value`).

The API key is **not** stored in `sherpa.toml`: rocale-cli reads `ROBLOX_API_KEY`, or you can pass
`--apiKey <key>` after `--` (it is forwarded verbatim). The entry script is always
`[test].entrypoint`. `sherpa test` validates that `universe_id` and `place_id` are present before
launching the runner.

## `[plugins.<name>]`

Plugin-owned configuration. The value must be a table, but its contents are not interpreted by
sherpa and may be nested. The table is:

* printed under `plugins` by `sherpa metadata --format-version=1`;
* passed to `sherpa-<name>` as the JSON object in `SHERPA_PLUGIN_CONFIG` (an empty object when the
  plugin has no configuration).

```toml
[plugins.deploy]
universe_id = 123456789
place_id = 987654321
channel = "production"
```

Here `deploy` is the external command name: `sherpa deploy` looks for `sherpa-deploy` and receives
this table. See [COMMANDS.md](COMMANDS.md#sherpa-name-external-commands) for the full context
contract.

## Presets and generated `sherpa.toml`

`sherpa init` writes one of seven presets. The generated file always contains `[project]`, `[editor]`,
`[build.dev]`, `[build.prod]` and `[check]`, plus `[test]` when a test runner is selected. Roblox
presets also emit aliases:

| Preset | `runtime` | `target` | Aliases | Default test runner | `rokit.toml` pins |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `roblox-game` | `roblox` | `game` | `shared`, `server`, `client` | `lute` | `stylua`, `luau-lsp`, `rojo`, `darklua`, `lute` |
| `roblox-plugin` | `roblox` | `plugin` | `shared` | `lute` | `stylua`, `luau-lsp`, `rojo`, `darklua`, `lute` |
| `roblox-package` | `roblox` | `package` | `shared` | `lute` | `stylua`, `luau-lsp`, `rojo`, `darklua`, `lute` |
| `lune-app` | `lune` | `general` | none | `lune` | `stylua`, `luau-lsp`, `lune` |
| `lune-package` | `lune` | `package` | none | `lune` | `stylua`, `luau-lsp`, `lune` |
| `lute-app` | `lute` | `general` | none | `lute` | `stylua`, `luau-lsp`, `lute` |
| `lute-package` | `lute` | `package` | none | `lute` | `stylua`, `luau-lsp`, `lute` |

`lute` and `lune` are both pinned when the test runner differs from the project runtime (for
example a Roblox project whose `[test].runner` is `lune` pins `lune` as well). Selecting `--test=rocale`
on a Roblox project replaces the test-runner pin with `rocale-cli`. `pesde` is deliberately not
pinned; it is a `PATH` tool reported by `doctor`.

The generated `pesde.toml` follows the runtime and target:

| Runtime / target | `target.environment` | `target.lib` / `target.bin` |
| :--- | :--- | :--- |
| any `package` | `roblox` for Roblox, `lune` for Lune, `luau` for Lute | `lib = "<src>/init.luau"`; Roblox packages also get `build_files = ["<src>"]` |
| `lune` / `lute` non-package | `lune` / `luau` | `bin = "<project.entry>"` |
| Roblox `game` / `plugin` | `roblox` | none (Rojo builds the place) |

## Generated files

`sherpa` owns these files; do not hand-maintain them:

* `default.project.json` — Rojo tree (Roblox only). Generated only when missing; package directories
  that appear later are linked automatically (`ReplicatedStorage.Packages`,
  `ServerScriptService.ServerPackages`). `sherpa sync --force-rojo` regenerates it.
* `.sherpa/build.project.json`, `.sherpa/dev.project.json` — derived Rojo trees;
* `.luaurc` — project aliases, package directory aliases (`roblox_packages`,
  `roblox_server_packages`, `luau_packages`, plus `pkg`/`spkg` for Roblox), runtime typedef aliases
  from `lune setup` / `lute setup`, and `languageMode` from `[check].strict`;
* `stylua.toml` and `.sherpa/darklua.<profile>.json`;
* `.gitignore` block, `rokit.toml`, `pesde.toml` (only when missing; invalid names/indices are
  repaired), `sourcemap.json`, `.sherpa/globalTypes.d.luau`;
* `.vscode/settings.json`, `.vscode/extensions.json`, `.vscode/tasks.json`;
* `.sherpa/state.json` — the `sherpa.toml` hash (plus package-directory presence) that decides
  whether the next command has to re-run `sync`. Editing `sherpa.toml` or installing a package makes
  the next command sync automatically.

A `rokit.toml` generated by sherpa carries a `# sherpa-managed` marker and is regenerated on every
sync, so removing a tool from a preset drops its pin. A hand-written file is only extended with
missing pins; its existing lines are kept.

## Vendored batteries

`@batteries/toml`, `@batteries/cli`, `@batteries/richterm` and `@batteries/collections/deque` are
vendored from the Lute repository under `vendor/batteries/` because Lute 1.0.1 does not expose them at
runtime. See [vendor/NOTICE.md](../vendor/NOTICE.md) for the snapshot details.

## Linting and formatting

The repository itself is checked with `lute check src tests`, `lute lint src tests`, `stylua --check
src tests`, `lute run tests/run.luau` and `lute compile src/main.luau --output build/sherpa`.
Strict typing comes from `.luaurc` (`"languageMode": "strict"`); source files do not carry
per-file `--!strict` directives. Generated templates stay compatible with every runtime they target.
