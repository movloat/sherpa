# Technical specification: prototype of the `sherpa` CLI (v0.1) on Lute

> Status: implemented in v0.1. This document describes the behaviour the release targets; where the
> engine forced a different approach, the code and [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md)
> record the outcome.

## 1. Goal

Implement a working cross-platform (Windows, macOS, Linux) prototype of the **`sherpa`** CLI in
**Luau** for the **Lute** runtime (v1.0+). The tool must compile into a single standalone binary with
`lute compile` and cover the whole lifecycle of a Luau/Roblox project: initialisation, config
generation, VS Code setup, dev mode (`rojo` + `darklua`), prod builds, checks, tests, CI, diagnostics,
Git hooks and a `pesde` wrapper.

---

## 2. Tech stack and hard Lute constraints

1. **Language and typing:** Luau strict mode, configured once in `.luaurc` with
   `"languageMode": "strict"`. Source files do not carry per-file `--!strict` directives.
2. **Lute modules (use them, do not reinvent):**
   * `@lute/fs` — file system access and `fs.watch`.
   * `@lute/process` — external tools (`process.run`, `process.system`), environment variables,
     `process.onSignal`, `process.cwd`, `process.exit`.
   * `@lute/crypto` — hashing `sherpa.toml` for `.sherpa/state.json`.
   * `@std/json` — plain JSON serialisation/parsing.
   * `@std/path` — cross-platform path building and normalisation.
   * `@std/net` — downloading `globalTypes.d.luau`.
   * `@std/task` — `task.wait`, `task.spawn`, `task.defer`, `task.cancel` (for debounce and coroutines).
   * `@std/io` — reading user input and printing.
   * `@batteries/toml` — parsing `sherpa.toml`.
   * `@batteries/cli` — parsing CLI arguments and flags.
   * `@batteries/richterm` — ANSI styling of output.
   * *Note:* verify the exact signatures of `@batteries/*` and `@std/*` in the installed Lute version
     and adapt the wrappers in `src/utils/` and `src/tools/runner.luau` if they differ.
3. **Lute constraints (mandatory):**
   * **`lute compile` autonomy:** reading static templates from disk relative to the binary is
     forbidden. Every preset file in `src/templates/` must be a `.luau` module returning
     `{ [string]: string }` (a `relative_path -> content` map).
   * **No raw terminal mode:** interactive menus in `sherpa init` must be plain numbered lists
     (`1`, `2`, `3`) with a default chosen by `Enter` — no arrow-key reading.
   * **No streamed stdout and no `child:kill()`:** long-lived `rojo serve` and `pesde` forwarding must
     run with `stdio = "inherit"` (this keeps colours/TTY and lets `Ctrl+C` terminate the children
     natively through the OS process group). Short-lived tools (`rojo sourcemap`, `darklua`, `stylua`,
     `luau-lsp`, `git`) use `process.run` with captured `stdout`/`stderr` and `exitcode`.
   * **Cross-platform (Windows + POSIX):** build every path with `@std/path`; normalise separators to
     forward slashes when generating JSON/TOML configs (`.luaurc`, `darklua`, `rojo`). Find binaries
     with `where` (Windows) / `which` (Unix) or by scanning `PATH` directly, honouring `.exe`/`.cmd`
     on Windows.

---

## 3. Project structure

Create a repository with the following structure and a root `.luaurc` with aliases for `sherpa`
itself:

```json
{
  "aliases": {
    "commands": "./src/commands",
    "core": "./src/core",
    "generators": "./src/generators",
    "editors": "./src/editors",
    "tools": "./src/tools",
    "templates": "./src/templates",
    "utils": "./src/utils"
  }
}
```

```text
sherpa/
├── .luaurc
├── src/
│   ├── main.luau                 # entry point, subcommand routing, error handling
│   ├── types.luau                # all shared data types
│   ├── commands/
│   │   ├── init.luau
│   │   ├── sync.luau
│   │   ├── dev.luau
│   │   ├── build.luau
│   │   ├── check.luau
│   │   ├── test.luau
│   │   ├── ci.luau
│   │   ├── doctor.luau
│   │   ├── hooks.luau
│   │   └── pkg.luau              # add / install / upgrade -> pesde
│   ├── core/
│   │   ├── config.luau           # parsing, validation, normalisation and defaults for sherpa.toml
│   │   ├── state.luau            # .sherpa/state.json (config hash, auto sync)
│   │   ├── context.luau          # project root discovery, ProjectContext
│   │   ├── pipeline.luau         # orchestrating sourcemap -> darklua -> rojo build
│   │   └── watcher.luau          # fs.watch wrapper with debounce and a serialised queue
│   ├── generators/
│   │   ├── luaurc.luau
│   │   ├── stylua.luau
│   │   ├── rojo.luau
│   │   ├── darklua.luau
│   │   └── gitignore.luau
│   ├── editors/
│   │   ├── init.luau             # autodetection and routing by editor.type
│   │   └── vscode.luau           # extension detection, JSONC patch, fileNesting
│   ├── tools/
│   │   ├── runner.luau           # generic @lute/process wrapper + binary lookup
│   │   ├── rojo.luau
│   │   ├── darklua.luau
│   │   ├── stylua.luau
│   │   ├── luau_lsp.luau
│   │   ├── pesde.luau
│   │   └── git.luau
│   ├── templates/
│   │   ├── init.luau
│   │   ├── roblox_game.luau
│   │   ├── roblox_plugin.luau
│   │   ├── roblox_package.luau
│   │   ├── lune_general.luau
│   │   ├── lune_package.luau
│   │   └── lute_general.luau
│   └── utils/
│       ├── ui.luau               # styled output, prefixes, spinner/timing, prompts
│       ├── fs_extra.luau         # ensureDir, cleanDir, readFileSafe, writeIfChanged
│       ├── jsonc.luau            # comment stripper + surgical JSONC patcher
│       ├── toml_writer.luau      # Luau table -> valid TOML serialiser
│       └── errors.luau           # typed CLI errors with exit codes
└── tests/
    ├── jsonc.test.luau
    ├── toml_writer.test.luau
    ├── config.test.luau
    └── generators.test.luau
```

---

## 4. Data contracts (`src/types.luau` and `src/core/config.luau`)

### 4.1 Types and validation

```luau
export type Runtime = "roblox" | "lune" | "lute"
export type Target = "game" | "plugin" | "package" | "general"
export type EditorType = "vscode" | "zed" | "neovim" | "none"
export type TestRunner = "lune" | "lute" | "rocale"
```

Validation rules in `core/config.luau`:

* Required fields: `project.name` (non-empty string), `project.runtime`.
* `(runtime, target)` validation:
  * `roblox`: `"game" | "plugin" | "package"` (default `"game"`).
  * `lune`: `"general" | "package"` (default `"general"`).
  * `lute`: the field is optional, `nil | "general" | "package"` (default `"general"`).
  * An incompatible pair produces a clear error listing the allowed values.
* Defaults:
  * `project.src = "src"`
  * `editor.type = "none"`, `editor.nesting = true`
  * `build.dev.sourcemap = true`
  * `build.prod.minify = true`, `build.prod.inline_constants = true`, `build.prod.define = {}`
  * `check.strict = true`, `check.format = true`
  * `tools.rojo.port = 34872`
* `[aliases]` normalisation: if a key starts with `"@"` (for example `"@shared"`), strip the leading
  `"@"` before storing it in the normalised structure.

### 4.2 Project context (`src/core/context.luau`)

* `Context.findRoot(startDir?)`: walks up from `process.cwd()` to the file system root looking for
  `sherpa.toml`. If not found, returns a structured error
  `"sherpa.toml not found. Run 'sherpa init' to create a project."`.
* Holds computed absolute paths: `root`, `sherpaDir` (`<root>/.sherpa`), `distDir`
  (`<root>/.sherpa/dist`), `distDevDir` (`<root>/.sherpa/dist-dev`), `sourcemapPath`
  (`<root>/.sherpa/sourcemap.json`), `buildProjectPath`, `devProjectPath`, `configPath`,
  `config: SherpaConfig`, `isWindows: boolean`.

### 4.3 Auto sync (`src/core/state.luau`)

* Stores `.sherpa/state.json` shaped as:

  ```json
  {
    "configHash": "<sha256_hex>",
    "sherpaVersion": "0.1.0",
    "lastSync": 1700000000
  }
  ```

* `State.ensureSynced(ctx, syncFn)`: computes the hash of the raw `sherpa.toml` text (plus whether the
  `roblox_packages` / `roblox_server_packages` / `luau_packages` folders exist). If the hash differs
  from the stored one, or `.sherpa/` is missing, calls `syncFn(ctx, { silent = true })`.

---

## 5. Implementation details of the critical utilities

### 5.1 `src/utils/fs_extra.luau`

* `writeIfChanged(filePath: string, content: string): boolean`: reads the current file (if any); if the
  content matches byte for byte, does **not** write and returns `false`. Otherwise creates parent
  directories (`ensureDir`), writes the file and returns `true`. This prevents needless `luau-lsp` and
  `rojo` re-indexing.
* `cleanDir(dirPath: string)`: safely empties `.sherpa/dist` before a clean build, recreating the
  directory.

### 5.2 `src/utils/jsonc.luau`

Must provide two pure functions (covered by tests!):

1. `jsonc.parse(text: string): any`:
   * A character scanner tracking `inString` and `\"` escaping.
   * Strips single-line `// ...` up to `\n` and block `/* ... */` comments (outside strings).
   * Removes dangling commas before `}` and `]` (outside strings).
   * Passes the cleaned string to `@std/json`.
2. `jsonc.patchTopLevel(text: string, updates: { [string]: any }): string`:
   * Designed to edit `.vscode/settings.json` safely while preserving all user comments and formatting.
   * If the file is empty or has no `{}`, generates formatted JSON with 2-space indentation.
   * For every key `k` in `updates`:
     * Scans the top level (brace depth `depth == 1`, ignoring strings and comments).
     * If the key exists, computes the exact byte range `[valStart, valEnd]` of its value (supporting
       strings, numbers, booleans, arrays `[...]`, objects `{...}` with correct nesting) and replaces
       only that range with the serialised value.
     * If the key is missing, inserts `"key": <serialized>` before the final top-level `}`, carefully
       adding a comma after the previous non-empty property when needed.

### 5.3 `src/utils/toml_writer.luau`

* `tomlWriter.encode(tbl: { [string]: any }): string`:
  * Writes scalar keys first (`string`, `number`, `boolean`, flat arrays of primitives), sorted
    alphabetically for deterministic output (important for `writeIfChanged`).
  * Then writes nested tables as `[section]` / `[section.subsection]`.
  * Escapes strings correctly (`\"`, `\\`, `\n`).

---

## 6. Generators (`src/generators/`)

All generators must be pure functions `(ctx: ProjectContext) -> string` (or a table of files) so they
can be tested without the file system.

1. **`generators/luaurc.luau` -> `.luaurc` (root):**
   * Reads `[aliases]` from `config`. Converts values into relative paths with `./` and forward
     slashes (`"shared": "./src/shared"`).
   * Checks whether the `pesde` folders exist in the root (`roblox_packages`,
     `roblox_server_packages`, `luau_packages`). If a folder exists and no alias with that name was
     overridden manually, adds it to `.luaurc` (for example
     `"roblox_packages": "./roblox_packages"`).
   * For the `roblox` runtime, also adds the short package aliases when the folders exist:
     `"pkg": "./roblox_packages"` and `"spkg": "./roblox_server_packages"`. A user alias with the
     same name always wins.
   * Adds `"languageMode": "strict"` when `check.strict == true`.

2. **`generators/stylua.luau` -> `stylua.toml` (root):**
   * Base defaults: `column_width = 120`, `line_endings = "Unix"`, `indent_type = "Tabs"`,
     `indent_width = 4`, `quote_style = "AutoPreferDouble"`.
   * Merges every field from `config.tools.stylua` over the defaults (when set). Serialises through
     `toml_writer`.

3. **`generators/rojo.luau` (only for `runtime == "roblox"`):**
   * Generates `default.project.json` (root) **only if it does not exist yet** (or if the
     `sync --force-rojo` flag is passed), so a hand-written DataModel tree is never overwritten.
     Structure depends on `target`:
     * `game`: `DataModel` with `ReplicatedStorage.Shared -> src/shared`,
       `ServerScriptService.Server -> src/server`,
       `StarterPlayer.StarterPlayerScripts.Client -> src/client` (+ `roblox_packages` mapped to
       `ReplicatedStorage.Packages` and `roblox_server_packages` to
       `ServerScriptService.ServerPackages` when those folders exist).
     * `plugin` / `package`: root `$path` pointing at `src`.
   * **Always** generates `.sherpa/build.project.json` and `.sherpa/dev.project.json`: reads the
     current `default.project.json`, walks the JSON tree recursively and rewrites every `$path`
     starting with `config.project.src` (for example `"src/shared"`) into the path relative to
     `.sherpa/` — `"dist/shared"` for the build project, `"dist-dev/shared"` for the dev one — while
     other paths (for example `"roblox_packages"`) get a `"../"` prefix so they resolve correctly
     from inside `.sherpa/`.

4. **`generators/darklua.luau` -> `.sherpa/darklua.dev.json` and `.sherpa/darklua.prod.json`:**
   * Common rule for both profiles (`runtime == "roblox"`):

     ```json
     {
       "rule": "convert_require",
       "current": { "name": "luau" },
       "target": {
         "name": "roblox",
         "rojo_sourcemap": ".sherpa/sourcemap.json",
         "indexing_style": "wait_for_child"
       }
     }
     ```

   * **`darklua.dev.json`:** only `convert_require` (plus optional `tools.darklua.extra_rules`).
   * **`darklua.prod.json`:**
     * `convert_require`
     * If `build.prod.define` is set, add a `{ "rule": "inject_global_value", "identifier": key,
       "value": value }` rule per pair.
     * If `build.prod.inline_constants == true`, add `"compute_expression"`,
       `"remove_unused_if_branch"`, `"remove_unused_while"`, `"filter_after_early_return"`.
     * If `build.prod.minify == true`, add `"remove_comments"`, `"remove_empty_do"`,
       `"remove_spaces"`, `"rename_variables"`.
     * Append `tools.darklua.extra_rules` at the end of the rule array.

5. **`generators/gitignore.luau` -> `.gitignore`:**
   * Never overwrites an existing file; appends the missing lines under the `# sherpa` block:
     `.sherpa/`, `build/`, `*.rbxl.lock`, `*.rbxlx.lock`.

---

## 7. VS Code setup (`src/editors/vscode.luau`)

1. **Editor autodetection (`editors/init.luau`):**
   * Checks for a `.vscode/` directory in the project, a `code` binary in `PATH`, or the
     `VSCODE_PID` / `TERM_PROGRAM == "vscode"` environment variables.
2. **VS Code extension detection:**
   * Tries `code --list-extensions` (cached for the run). If `code` is unavailable, inspects
     `~/.vscode/extensions/` for folders prefixed with `johnnymorganz.luau-lsp-` and
     `johnnymorganz.stylua-`.
3. **Patching `.vscode/settings.json` through `utils/jsonc.luau`:**
   * Builds the `updates` table:
     * If `luau-lsp` is found:
       * `["luau-lsp.sourcemap.enabled"] = true` (for `roblox`)
       * `["luau-lsp.sourcemap.rojoProjectFile"] = "default.project.json"` (for `roblox`)
       * `["luau-lsp.require.mode"] = "relativeToFile"`
       * `["luau-lsp.types.definitionFiles"] = { ".sherpa/globalTypes.d.luau" }` (for `roblox`, when
         the file exists or will be downloaded)
     * If `stylua` is found:
       * `["[luau]"] = { ["editor.defaultFormatter"] = "JohnnyMorganz.stylua" }`
     * If `config.editor.nesting == true`:
       * `["explorer.fileNesting.enabled"] = true`
       * `["explorer.fileNesting.patterns"]` — **merge** with the user's existing patterns (never wipe
         foreign ones), adding/updating the key:
         `"sherpa.toml": "pesde.toml, pesde.lock, .luaurc, stylua.toml, default.project.json"`

---

## 8. Detailed command logic (`src/commands/`)

### 8.1 `sherpa init`

1. Check whether `sherpa.toml` already exists (if so, ask for confirmation or exit with an error).
2. Interactive input through `ui.select`:
   * Project name (default: the current folder name).
   * Runtime: `1) roblox`, `2) lune`, `3) lute`.
   * Target (depends on the runtime): for `roblox` (`game` / `plugin` / `package`), for `lune`
     (`general` / `package`), for `lute` — skip (use `general`).
   * Editor: show the detected editors + a `skip (none)` entry.
3. Create the files from `templates/<runtime>_<target>.luau`, write `sherpa.toml`, a minimal
   `pesde.toml` (if missing), and update `.gitignore`. The `pesde.toml` name is `scope/name` with
   both halves slugified from `project.name` to `a-z`, `0-9` and `_` (`My Game` -> `my_game/my_game`),
   because pesde rejects anything else and then cannot load the project at all. The manifest also
   carries `[indices] default = "https://github.com/pesde-pkg/index"`: pesde has no implicit
   registry, and without it the first dependency fails with `index named default not found in
   manifest`.
4. Call `commands/sync.run(ctx)`.
5. If `.git` is missing, run `git init`. Check `git config user.name` and `git config user.email`. If
   both are non-empty, run `git add -A` and `git commit -m "chore: init project with sherpa"`.
   Otherwise print a warning: `"Git identity not configured; skipping initial commit."`.

### 8.2 `sherpa sync`

1. Load `ctx`. Create `.sherpa/`.
2. Run the generators (`.luaurc`, `stylua.toml`, `rojo`, `darklua`, `.gitignore`) through
   `writeIfChanged`.
3. For `runtime == "roblox"`: if `.sherpa/globalTypes.d.luau` is missing, download it from
   `https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau` via
   `@std/net` (on a network error print a soft warning, never fail).
4. Apply editor settings (`editors.sync(ctx)`).
5. Store the new hash in `.sherpa/state.json`.
6. Print a short report (which files were updated, which were left untouched).

### 8.3 `sherpa add / install / upgrade` (`commands/pkg.luau`)

1. Verify that `pesde` is in `PATH`.
2. Forward all arguments to `pesde <subcmd> <args...>` with `stdio = "inherit"`.
3. If the exit code is non-zero, exit with the same code.
4. Post-hook: call `sync` (to pick up new `*_packages` in `.luaurc` and `build.project.json`) and, if
   `runtime == "roblox"`, run
   `rojo sourcemap default.project.json -o .sherpa/sourcemap.json`.

### 8.4 `sherpa dev` + `core/watcher.luau` + `core/pipeline.luau`

Race-free architecture:

1. `State.ensureSynced(ctx)`.
2. **Cold start (strictly sequential):**
   * `cleanDir(ctx.distDevDir)`
   * If `runtime == "roblox"`: `rojo sourcemap default.project.json -o sourcemap.json` and regenerate
     `.sherpa/dev.project.json` (the build project with `$path`s pointing at `dist-dev/`)
   * `darklua process <src> .sherpa/dist-dev -c .sherpa/darklua.dev.json`
3. **Watcher (`core/watcher.luau`):**
   * Subscribe through `fs.watch` to `ctx.config.project.src` (and recursively to its subfolders when
     `fs.watch` is not recursive on the current OS — verify this and implement a fallback subscription
     to subdirectories as new folders are created) plus `default.project.json` and `sherpa.toml`.
   * **Debounce + serialised queue:** events accumulate for `80ms` with the flags `needsResync` (when
     `sherpa.toml` is touched), `needsSourcemap` (when the event is `rename`, a file was added/removed,
     or `default.project.json` changed) and `needsDarklua` (any change under `src/`).
   * If a new event arrives while a build is running (`isBuilding == true`), set `pendingBuild = true`
     and recompute right after the current build finishes, never starting two `darklua` runs at once.
   * Print a clear log with the `[sherpa]` prefix and rebuild time in ms (for example
     `[sherpa] Rebuilt in 42ms`).
4. **Long-lived `rojo serve` (for `runtime == "roblox"`):**
   * Started in a coroutine (`task.spawn`) after a successful cold start:
     `rojo serve .sherpa/dev.project.json --port <port>` with `stdio = "inherit"`. Serving the
     dedicated dev project keeps `sherpa build` (which owns `.sherpa/dist`) from deleting files
     under a running Rojo server — Rojo 7.7.1 panics with `Os { code: 2 }` when that happens.
   * `process.onSignal("SIGINT", ...)` handler: closes all `WatchHandle`s, prints
     `[sherpa] Shutting down...` and exits.

### 8.5 `sherpa build [--dev]`

1. `State.ensureSynced(ctx)`.
2. `cleanDir(ctx.distDir)`.
3. If `runtime == "roblox"`: generate `.sherpa/sourcemap.json`.
4. Pick the config: `.sherpa/darklua.dev.json` (with `--dev`) or `.sherpa/darklua.prod.json`.
5. Run `darklua process <src> .sherpa/dist -c <darkluaConfig>`.
6. If `runtime == "roblox"` and `build.prod.output` is set: make sure the parent folder exists and run
   `rojo build .sherpa/build.project.json -o <output>`.
7. Print the resulting path, status and build time.

### 8.6 `sherpa check`

1. `State.ensureSynced(ctx)`.
2. For `runtime == "roblox"`: if `.sherpa/sourcemap.json` is missing, generate it.
3. Step 1 (when `check.format == true`): run `stylua --check <src>`.
4. Step 2: run `luau-lsp analyze` with these arguments:
   * For `roblox`: `--sourcemap=.sherpa/sourcemap.json` and (when downloaded)
     `--defs=.sherpa/globalTypes.d.luau`.
   * Common: `--ignore="*_packages/**"`, `--ignore=".sherpa/**"`, `<src>`.
5. Run both steps (never abort on `stylua`, so the user sees all problems at once), print a summary
   table of `[PASS]` / `[FAIL]` statuses and return exit code `1` if any step failed.

### 8.7 `sherpa test [-- extra args]`

1. `State.ensureSynced(ctx)`.
2. Verify that the `[test]` section exists (`runner` and `entrypoint`). If not, fail with a clear error
   that includes a config example.
3. Build the command:
   * `lune`: `lune run <entrypoint> <extra...>`
   * `lute`: `lute <entrypoint> <extra...>`
   * `rocale`: `rocale-cli run --script <entrypoint>` + options from `[tools.rocale]` + `<extra...>`.
     `[project].runtime` must be `roblox`. `[tools.rocale]` carries `universe_id`, `place_id`,
     `load_project` / `load_place` / `load_version`, `output`, `timeout`, `poll_interval`,
     `lua_globals`, `binary_output` and `verbose`; the API key is `ROBLOX_API_KEY` (or an extra
     `--apiKey`). `sherpa test` rejects missing `universe_id`/`place_id`.
4. Run with `stdio = "inherit"` and return the runner's exit code.

### 8.8 `sherpa ci`

Run strictly sequentially (fail-fast on the first non-zero code):

1. If `pesde.toml` exists -> `pesde install --locked`.
2. `sherpa sync`.
3. `sherpa check`.
4. If the `[test]` section is configured -> `sherpa test`.
5. `sherpa build`.

### 8.9 `sherpa doctor`

Changes nothing on disk. Checks and prints statuses (`[OK]`, `[WARN]`, `[FAIL]`):

1. Availability and versions (`--version`) of the binaries in `PATH`: `git`, `pesde`, `stylua`,
   `luau-lsp`, `darklua`, `rojo` (when `roblox`) and the chosen test runner.
2. Presence and validity of `sherpa.toml`, freshness of the hash in `.sherpa/state.json`.
3. Presence of `.luaurc` and `.sherpa/globalTypes.d.luau` (for `roblox`).
4. Rojo plugin check in Studio (only `roblox`):
   * Windows: `%LOCALAPPDATA%\Roblox\Plugins`
   * macOS: `~/Documents/Roblox/Plugins`
   * Look for a file containing `rojo` (case-insensitive) with the `.rbxm` / `.rbxmx` extension. If
     absent, emit `[WARN]` with a hint.
5. Validate `.vscode/settings.json` syntax (through `jsonc.parse`) and look for conflicting keys.

### 8.10 `sherpa hooks <install|uninstall>`

1. Resolve the hooks path through `git rev-parse --git-path hooks`. If this is not a Git repository,
   fail with an error.
2. Work with the `<hooksDir>/pre-commit` file.
3. Use a block with markers:

   ```sh
   # >>> sherpa hook >>>
   sherpa check || exit 1
   # <<< sherpa hook <<<
   ```

4. `install`: if the file does not exist, create it with `#!/bin/sh` and the block; if it exists,
   replace the existing marker block or append one. On Unix run `chmod +x <hookPath>`.
5. `uninstall`: remove the block between the markers (and the file itself if nothing remains besides
   `#!/bin/sh` and blank lines).

### 8.11 `sherpa help [command]`

1. Without a command, print the banner (name and version), the usage line, the command list and the
   flag list, then exit 0.
2. With a command, print `sherpa <usage>` and the command description from the same table, then exit 0.
3. An unknown command prints an error and exits 2. Help runs before the command dispatcher, so the
   error is printed directly instead of being raised as a typed usage error.
4. `--help` is an alias for the same output, including `sherpa build --help`.

---

## 9. Implementation order for an AI agent

Implement in stages, verifying each stage before moving to the next:

1. **Stage 1 (infrastructure and utilities):** `src/types.luau`,
   `src/utils/{errors,ui,fs_extra,toml_writer,jsonc}.luau`, `src/tools/runner.luau`. Write and run
   `tests/jsonc.test.luau` and `tests/toml_writer.test.luau`.
2. **Stage 2 (config, state and generators):** `src/core/{config,context,state}.luau`,
   `src/generators/*`, `src/editors/{init,vscode}.luau`. Write and run `tests/config.test.luau` and
   `tests/generators.test.luau`.
3. **Stage 3 (basic commands and templates):** `src/templates/*`, `src/tools/git.luau`,
   `src/commands/{sync,init,doctor,hooks}.luau`, `src/main.luau`. Verify `sherpa init` and
   `sherpa sync` on a temporary folder.
4. **Stage 4 (pipeline, dev/build):** `src/tools/{rojo,darklua,stylua,luau_lsp,pesde}.luau`,
   `src/core/{pipeline,watcher}.luau`, `src/commands/{build,dev,check,test,ci,pkg}.luau`.
5. **Stage 5 (build and verification):** build the standalone binary with
   `lute compile src/main.luau` and run the end-to-end scenario on a generated Roblox project.

---

## 10. Acceptance criteria

- [ ] All code in `src/` passes strict type checking without errors (strict mode comes from `.luaurc`).
- [ ] All unit tests in `tests/` pass:
  * `jsonc.patchTopLevel` preserves single-line (`//`) and block (`/* */`) comments, updates an
    existing key correctly and adds a new one without breaking JSON.
  * The `rojo` generator correctly rewrites `$path` from `default.project.json` into
    `.sherpa/build.project.json` (`dist/`) and `.sherpa/dev.project.json` (`dist-dev/`).
  * The `luaurc` generator strips the leading `@` from aliases and picks up `roblox_packages`.
- [ ] `sherpa init` creates a ready project, handles a missing `git user.name` and configures
  `fileNesting` in `.vscode/settings.json`.
- [ ] Re-running `sherpa sync` with an unchanged `sherpa.toml` does not rewrite files on disk
  (`writeIfChanged` returns `false`).
- [ ] `sherpa dev` rebuilds `.sherpa/dist-dev` when a file under `src/` is saved, runs `rojo sourcemap`
  only on structural changes and never allows parallel `darklua` runs.
- [ ] `lute compile` builds the project into a standalone executable with no external dependency on
  the `src/templates/` folder.

---

## 11. v0.1.2 additions (presets, bootstrap, Lune/Lute parity)

This section is authoritative where it disagrees with sections 4–8, which describe v0.1.1.

### 11.1 New modules

| Module | Responsibility |
| :--- | :--- |
| `src/core/presets.luau` | the seven built-in presets (`roblox-game`, `roblox-plugin`, `roblox-package`, `lune-app`, `lune-package`, `lute-app`, `lute-package`): runtime, target, description, default `[test]` runner |
| `src/core/typedefs.luau` | runs `lune setup` / `lute setup` in `.sherpa/typedefs/`, harvests the `.luaurc` aliases it writes, caches them per runtime, removes the scratch directory |
| `src/tools/lune.luau`, `src/tools/lute.luau` | argv builders for `lune run`/`build` and `lute check`/`lint`/`run`/`compile`; `available()` helpers |
| `src/commands/run.luau` | `sherpa run [-- args...]` |

### 11.2 Config additions (`src/core/config.luau`)

* `[project].entry` — entrypoint for `run`/`dev`/`build`; defaults to `src/main.luau` (`lune`, `lute`)
  and `src/main.server.luau` (`roblox`). An absolute path is a config error.
* `[editor].extensions`, `[editor].tasks` — write `.vscode/extensions.json` / `.vscode/tasks.json`
  (both default `true`).
* `[check].lute` — run `lute check` + `lute lint` on the `lute` runtime (default `true`).

### 11.3 Toolchain and `rokit.toml`

* `src/toolchain.luau` holds every pin and the per-runtime sets: core `stylua`, `luau-lsp`; plus
  `rojo` + `darklua` (roblox), `lune` (lune), `lute` (lute), plus the `[test]` runner (`lune`,
  `lute`, `rocale-cli`). `pesde` is deliberately unpinned (rokit would require a trust prompt per tool);
  `Toolchain.doctorTools` is the set `doctor` expects on `PATH`.
* `src/generators/rokit.luau`:
  * `generate(config)` — a managed file, carrying `# sherpa-managed`;
  * `update(existing, config)` — a managed file is regenerated (a preset switch drops stale tools); a
    hand-written file only gains the pins it is missing, appended inside `[tools]`.
* `init` writes `rokit.toml` before `sync`, then runs `rokit install --no-trust-check`
  (`--no-install` skips it). `sync` re-runs `Rokit.update` on every invocation.

### 11.4 `sherpa init`

Order: resolve preset/runtime/target/test runner → write `sherpa.toml` → scaffold the template →
scaffold `tests/run.luau` when a runner is configured → write `rokit.toml` → `rokit install` →
`sync` → `git init` + first commit. `--preset` wins over `--runtime`; the interactive flow starts
with a preset menu whose last entry is `custom` (the runtime/target prompts).

### 11.5 `sherpa sync`

`.luaurc` now receives the runtime typedef aliases from `core/typedefs` (user aliases win, the
home-relative paths are not normalized). `roblox_packages` / `roblox_server_packages` are linked into
an existing `default.project.json` through `Rojo.linkPath` before the build/dev trees are derived from
it, and `editors.sync` returns the list of `.vscode/` files it changed.

### 11.6 Pipelines

* `dev`: roblox unchanged (darklua → `.sherpa/dist-dev` + `rojo serve`); lune/lute run the entrypoint
  once and re-run it on every change (synchronously — `run` exists for long-running entrypoints).
* `build`: darklua runs for `roblox` only. With `profile == "prod"` and `build.prod.output` set, the
  artifact comes from `rojo build`, `lune build` or `lute compile`. The compilers receive the entry
  **relative to the project root**: an absolute entry makes `lute compile` emit a binary that fails
  with `could not reset to requiring context`.
* `check`: `stylua --check`, `luau-lsp analyze`, and on `lute` also `lute check` + `lute lint`.
  `luau-lsp analyze` ignores `**/.lute/**` and `**/.lune/**`: those directories hold the runtime's own
  typedefs, and analysing them fails an otherwise clean project.
* `doctor`: reports the tools `Toolchain.doctorTools` names, `rokit`, the runtime typedef alias and
  the linked package directories; `--fix` runs `rokit install --no-trust-check` and `sync` first.

### 11.7 CLI parsing

`--flag value` is accepted for the value flags in `Args.valueFlags` (`name`, `runtime`, `target`,
`editor`, `preset`, `test`), next to `--flag=value`. Switches never consume the following token, so
`init demo --yes --preset lute-app` keeps both the directory and the preset.

### 11.8 v0.1.2 acceptance criteria

- [ ] `sherpa init` for any preset leaves `doctor`, `check`, `test` and `build` green with no manual
      edits; a pure Lune/Lute project never installs `rojo`.
- [ ] `.luaurc` carries the runtime typedef aliases, and `luau-lsp analyze` does not analyse the
      global typedef stores.
- [ ] `[test].runner` adds its runtime to `rokit.toml` in a Roblox project.
- [ ] `.vscode/settings.json`, `extensions.json` and `tasks.json` are written and merged, and a second
      `sync` changes nothing.
- [ ] `doctor --fix` repairs a missing toolchain / missing typedefs, then reports.

---

## 12. v0.1.3 additions (tasks, build profiles, external commands)

Authoritative where it disagrees with sections 4–11.

### 12.1 New modules

| Module | Responsibility |
| :--- | :--- |
| `src/core/tasks.luau` | `[tasks]` and `[hooks]`: command lines, hook lists, watch-glob matching, shell execution |
| `src/core/external.luau` | `sherpa-<name>` discovery: candidate filenames per platform, `.sherpa/bin/` then `PATH`, plugin listing for `help` |
| `src/utils/glob.luau` | dependency-free glob matcher for `watch` patterns: `*` (one segment), `?`, `**` (any depth), plus `staticPrefix` |
| `src/commands/task.luau` | `sherpa task <name> [-- args]` and the task/hook listing |

### 12.2 Config additions (`src/core/config.luau`, `src/types.luau`)

* `[tasks] <name> = "command"` or `{ cmd = "...", watch = ["glob", ...] }`. Task names are restricted
  to `[%w_%-%.]+`; an empty command is an error.
* `[hooks]` with exactly `pre_build`, `post_build`, `pre_check`, `pre_test`. An unknown hook key, a
  non-array value or a name that is not a declared task is a config error.
* `[build.dev]`, `[build.prod]` and `[build.profiles.<name>]` all normalize to
  `types.BuildProfileConfig` (`minify`, `inline_constants`, `sourcemap`, `define`, `output`). A named
  profile takes `inherits` (default `prod`), its `define` merges **over** the parent, and cycle /
  unknown-parent / reserved-name (`dev`, `prod`) cases are config errors.
* `Config.profileNames(config)` (`dev`, `prod`, then named ones sorted), `Config.buildProfile`,
  `Config.hasProfile`.
* `types.BuildProfile` is now `string`.

### 12.3 Commands

* `sherpa task <name> [-- args...]` — runs the command line through the shell from the project root
  (`Runner.shellArgv`: `%ComSpec% /d /s /c` on Windows, `sh -c` elsewhere). Forwarded arguments are
  quoted when they contain anything outside `[%w%-%._/:=@%+]`.
* Hooks: `build` runs `pre_build` before the pipeline and `post_build` after it, `dev` runs
  `pre_build` at cold start, `check` runs `pre_check`, `test` runs `pre_test`. A non-zero hook exit
  code becomes the command's exit code.
* `sherpa build --profile=<name>` and `sherpa dev --profile=<name>`; `--dev` is the legacy alias for
  `--profile=dev`. `Main.profile` validates the name against `Config.hasProfile`.
* Unknown commands return `nil` from `Main.dispatch`; `Main.run` then looks for `sherpa-<name>` in
  `.sherpa/bin/` and `PATH`, runs it with the raw argument tail and returns its exit code. Without a
  plugin the command exits 2 with a single error line. `sherpa help` prints an `External commands:`
  section when any plugin is discoverable.

### 12.4 Pipeline

* `sync` writes `.sherpa/darklua.<profile>.json` for every profile; `Pipeline.build` resolves the
  profile and builds the artifact its `output` names (any profile, not just `prod`).
* `core/watcher.luau` reports absolute paths in `Batch.files`; `dev` converts them to project-relative
  paths, matches them against task globs, and adds `Tasks.watchRoots` (collapsed to the shallowest
  prefix) to the watch set. Watched tasks run before the rebuild of the batch; on Lune/Lute the
  entrypoint reruns only when a file under `src/` or the entrypoint itself changed.

### 12.5 v0.1.3 acceptance criteria

- [ ] `sherpa task <name>` runs a project command and propagates its exit code; bare `sherpa task`
      lists tasks and hooks.
- [ ] `pre_build`/`post_build`/`pre_check`/`pre_test` fire from `build`/`dev`/`check`/`test`, and a
      failing hook fails the command.
- [ ] A task with `watch` globs reruns in `sherpa dev` when a matching file changes, before the
      rebuild, and its directory is watched automatically.
- [ ] `sherpa build --profile=<name>` generates `.sherpa/darklua.<name>.json` and produces that
      profile's `output`; an unknown profile exits 2 listing the available names.
- [ ] `sherpa <unknown>` executes `sherpa-<unknown>` from `.sherpa/bin/` or `PATH` with verbatim
      arguments and propagates the exit code; `sherpa help` lists discovered plugins.

---

## 13. v0.1.4 additions (modern Luau, docs split, tool/preset audit)

Authoritative where it disagrees with sections 4–12.

### 13.1 Modern Luau

* Non-reassigned bindings use `const`; mutable bindings and recursive/mutually recursive local
  functions stay `local`. Local functions that are not recursive use `const function`.
* Parsed `sherpa.toml` data and dynamic config inputs use `unknown` instead of `any`; values are
  cast only after runtime validation.
* `.luaurc` remains the single source of `languageMode = "strict"`; no per-file `--!strict`.
* Generated templates and the starter test stay compatible with every runtime they target (Lune
  0.10.5 does not accept `const`), so template code keeps `local`.

### 13.2 Documentation

* `docs/CONFIG.md` is the complete `sherpa.toml` reference (sections, defaults, presets, generated
  files, toolchain pins).
* `docs/COMMANDS.md` is the complete command reference with the tool execution order for every
  command.
* `README.md` is a short landing page linking to both.

### 13.3 Config and tools

* `[tools.rocale]` is parsed into `types.RocaleOptions` and is valid only when
  `[test].runner = "rocale"`; that runner requires the section, requires `runtime = "roblox"`, and
  accepts at most one load option. `sherpa doctor` reports missing rocale settings and
  `ROBLOX_API_KEY`; `sherpa init --test=rocale` writes a commented skeleton.
* Presets and their pins are the documented seven (`roblox-*`: `stylua`, `luau-lsp`, `rojo`,
  `darklua`, `lute`; `lune-*`: `stylua`, `luau-lsp`, `lune`; `lute-*`: `stylua`, `luau-lsp`,
  `lute`). A non-default test runner adds its pin; `rocale` pins `rocale-cli` (0.1.3).
* `sherpa init` rejects a `--runtime` that contradicts the selected preset.
* `pesde.toml` uses `[project].src` for `lib`/`build_files` and `[project].entry` for `bin`;
  Roblox packages get `build_files = [<src>]`.
* Package targets default `project.entry` to `src/init.luau`; `dev --profile` honors the selected
  profile's `sourcemap` flag at cold start.
* `sherpa init` skips the automatic commit when the project directory is already inside a Git
  repository, so a parent repository is never staged or committed by accident.

### 13.4 v0.1.4 acceptance criteria

- [ ] `src/` and `tests/` use `const` for non-reassigned bindings and keep `local` only for mutable
      or recursive cases.
- [ ] The test/format/lint/type-check gates are green and the binary compiles.
- [ ] `sherpa init --test=rocale` produces a config that parses, with `[tools.rocale]` only for the
      Roblox runtime; `sherpa test` uses the configured rocale options.
- [ ] `docs/CONFIG.md` and `docs/COMMANDS.md` cover every section and command; `README.md` links to
      them.

---

## 14. Project metadata, plugins and distribution (v1.0.0)

Authoritative where it disagrees with sections 4–13.

### 14.1 Config

* `[plugins.<name>]` is a reserved section: the value must be a table, but sherpa does not validate
  its contents. `SherpaConfig.plugins` stores each table as `{ [string]: TomlValue }`.
* Unknown sections and keys outside `[plugins]` remain ignored.

### 14.2 `sherpa metadata`

* `sherpa metadata [--format-version=1]` prints the normalized config (`project`, `aliases`,
  `editor`, `build` with resolved profiles, `tasks`, `hooks`, `test`, `check`, `tools`,
  `tool_pins`, `packages`, raw `plugins`) plus absolute `paths` (root, manifest, `.sherpa/`, sources,
  entry, dist, dev dist, sourcemap, build/dev projects, global types, state, package directories).
* Output is deterministic JSON with sorted keys and `format_version: 1`; another format version is
  a usage error.

### 14.3 External commands

* A valid project injects `SHERPA_MANIFEST_PATH`, `SHERPA_PROJECT_ROOT`, `SHERPA_PROJECT_NAME`,
  `SHERPA_RUNTIME`, `SHERPA_TARGET`, `SHERPA_SRC_DIR`, `SHERPA_ENTRY`, `SHERPA_CACHE_DIR`,
  `SHERPA_BIN`, `SHERPA_SYNC_NEEDED`, `SHERPA_PLUGIN_CONFIG` (the current plugin's table as JSON)
  and, for Roblox, `SHERPA_SOURCEMAP_PATH`.
* External commands from `PATH` still run outside a valid project, without project-specific
  variables. A malformed manifest does not block the external command.

### 14.4 Windows executable metadata

* `scripts/set-pe-metadata.ps1` stamps `ProductName`, `ProductVersion`, `FileVersion`,
  `CompanyName`, `FileDescription`, `LegalCopyright`, `OriginalFilename` and `InternalName` on the
  Windows release executable while preserving the appended Lute bytecode payload.
* Release binaries are unsigned; the release workflow has no code-signing step.

### 14.5 Distribution

* `install.sh` installs the Linux x86_64 release into `$HOME/.local/bin` (or `--dir`) and verifies
  `SHA256SUMS` when available.
* The Release workflow builds Linux x86_64, Windows x86_64 and macOS arm64 (`sherpa-macos-arm64`),
  generates `SHA256SUMS` and publishes `docs/release-notes/<tag>.md` as the release body. It can be
  dispatched for an existing tag to republish assets.
* A `winget` job updates the existing `movloat.sherpa` WinGet package when `WINGET_ENABLED=true`.
  The initial manifest pull request (<https://github.com/microsoft/winget-pkgs/pull/509752>) is
  pending moderation, so the job and its variables and secrets stay disabled until the package is
  accepted. A `homebrew` job renders the formula for macOS arm64 and Linux x86_64 and pushes it to
  `movloat/homebrew-tap` when `HOMEBREW_TAP_ENABLED=true`.
* Initial WinGet manifests and the bootstrap Homebrew formula live under `packaging/`.

---

## 15. Post-v1.0.0: Roblox defaults, `[tools]`/`[packages]` and pkg/tool commands

Authoritative where it disagrees with sections 4–14.

### 15.1 Roblox test runner default

* `roblox-game`, `roblox-plugin` and `roblox-package` presets default to `testRunner = "rocale"`; the
  interactive Roblox default and default choice order also prefer `rocale`. `lute`, `lune` and
  `none` remain selectable with `--test=<runner>`.
* Roblox presets pin `rocale-cli` instead of `lute`; `sherpa init` writes a commented
  `[tool_options.rocale]` skeleton.
* `sherpa init` seeds `rokit.toml` from the baseline tool versions, then runs one `rokit update` to
  resolve the latest releases and writes those exact versions into `[tools]` before running
  `rokit install --no-trust-check`. `--no-install`, a missing Rokit or a failed update leaves the
  baseline versions active (with a warning).

### 15.2 Declarative `[tools]` and `[packages]`

* `[tools]`: when present, string entries are the complete explicit Rokit pin list
  (`name = "spec"`); when absent, defaults are derived from the preset. `sherpa sync` generates
  `rokit.toml` from the resulting pins. An empty `[tools]` table is an explicit empty list.
* Tool option tables moved to `[tool_options.stylua|darklua|rojo|rocale]`; legacy
  `[tools.<option>]` tables remain accepted. Tool commands migrate legacy tables to
  `[tool_options.*]` before writing `[tools]`.
* `[packages]`: when present, `dependencies`, `dev_dependencies`, `peer_dependencies` and `indices`
  drive the corresponding sections of `pesde.toml`; flat `[packages]<alias> = { ... }` entries are
  regular dependencies. Unrelated `pesde.toml` fields are preserved. When absent, `pesde.toml`
  remains the dependency source for backward compatibility.
* Packaging declares Rokit as a dependency: WinGet uses `Rojo.Rokit >= 1.2.0` in the installer
  manifest and Homebrew depends on `movloat/tap/rokit` (formula pinned to 1.2.0).

### 15.3 Package and tool commands

* `sherpa add | install | update | remove [pkg|tool] [args...]`: the selector defaults to `pkg`
  when omitted (`sherpa add <name>` still means a package). `pkg` maps to `pesde add/install/update/
  remove`; `tool` maps `add`/`install`/`update` to `rokit add/install --no-trust-check/update`, and
  `remove tool` deletes the pin from `[tools]` and `rokit.toml` without deleting installed binaries.
* `sherpa upgrade` is a deprecated alias for `sherpa update` (which uses `pesde update`/`rokit
  update`).
* After `pkg add/remove`, the resulting `pesde.toml` dependency sections are mirrored into
  `[packages]`. After `tool add/update`, the resulting `rokit.toml` pins are captured into `[tools]`.

---

## 16. v1.2.0 additions (developer experience and CLI polish)

Authoritative where it disagrees with sections 4–15.

### 16.1 JSON Schema and editor wiring

* `src/core/schema.luau` generates a deterministic Draft-07 JSON Schema for every `sherpa.toml`
  section: `[project]`, `[aliases]`, `[editor]`, `[build.*]` (including named profiles), `[check]`,
  `[tasks]`, `[hooks]`, `[test]`, `[tools]`, `[tool_options.*]`, `[packages.*]` and `[plugins.*]`.
  Descriptions and enums come from the documented configuration contract.
* `sherpa schema` prints the schema to stdout. `sherpa sync` writes the same payload to
  `.sherpa/sherpa.schema.json` and tracks it with `writeIfChanged`.
* `sherpa init` prepends `#:schema ./.sherpa/sherpa.schema.json` to newly written manifests, so
  Taplo and Even Better TOML work without editor-specific setup.
* For VS Code, `sync` merges `"evenBetterToml.schema.associations"` with the entry
  `".*sherpa\\.toml": ".sherpa/sherpa.schema.json"` (existing associations are preserved) and adds
  `tamasfe.even-better-toml` to `.vscode/extensions.json` recommendations.

### 16.2 Typo suggestions

* `src/utils/suggest.luau` provides a dependency-free, case-insensitive Levenshtein distance and a
  closest-candidate lookup. Inputs of at least three characters accept an edit distance of up to 2;
  two-character inputs accept 1; one-character inputs are not guessed.
* Unknown root commands compare against every built-in command and discovered `sherpa-*` plugin
  (`.sherpa/bin/` and `PATH`) and print `Did you mean '<name>'?` when a candidate is close.
* Unknown `sherpa task <name>` names compare against `[tasks]` keys and include the hint in the usage
  error. `sherpa help <unknown>` uses the same root-command candidates.
* Suggestion output continues to use the existing `ui` output helpers, so `--no-color` and `NO_COLOR`
  are respected.

### 16.3 Shell completions

* `sherpa completions <bash|zsh|fish|powershell>` prints a native completion script to stdout.
  Scripts complete all built-in commands, their flags, `pkg`/`tool` selectors, presets, runtimes,
  targets and test runners, and complete the `help`, `hooks` and `completions` positional values.
* `sherpa completions --candidates=tasks` and `--candidates=profiles` form a lightweight internal
  helper that prints sorted names from the active project (no project or malformed manifest prints
  nothing and exits 0). The generated scripts use it for `sherpa task <Tab>` and
  `sherpa build --profile=<Tab>`.
* `sherpa help completions` and `docs/COMMANDS.md` document the command and installation examples.

### 16.4 v1.2.0 acceptance criteria

- [ ] `sherpa schema` and `sherpa sync` emit the same valid JSON Schema; `init` writes the `#:schema`
      directive and VS Code integration merges associations/extensions without clobbering user data.
- [ ] Mistyped commands, plugins and `[tasks]` names within edit distance 1–2 suggest the closest
      match, honoring `--no-color` and `NO_COLOR`.
- [ ] `sherpa completions` emits working scripts for all four shells, covers all commands/flags, and
      dynamically completes `[tasks]` and `[build.profiles]` names.
- [ ] All quality gates stay green, the binary compiles, and the release workflow publishes v1.2.0.

---

## 17. v1.3.0 additions (QoL: editor presentation and completion install)

Authoritative where it disagrees with sections 4–16.

### 17.1 VS Code file nesting and exclusions

* When `editor.nesting = true` (the default), `src/editors/vscode.luau` merges the existing
  `explorer.fileNesting.patterns` and sets:
  * `explorer.fileNesting.enabled = true`;
  * the `sherpa.toml` group to `pesde.toml`, `pesde.lock`, `rokit.toml`, `.luaurc`, `.gitignore`,
    `stylua.toml`, `default.project.json` and `sourcemap.json`;
  * `files.exclude` entries for `.vscode` and `.sherpa`.
* Existing user nesting patterns and exclusions are preserved. The exclusions are visual only:
  `.vscode` settings, extensions and tools still read `.sherpa` files by path.
* `sherpa sync` help, `docs/COMMANDS.md`, `docs/CONFIG.md` and `init` output tell the user which
  files are nested or hidden.

### 17.2 Automatic shell completion installation

* `src/core/completions_install.luau` detects the shell that launched sherpa by walking the ancestor
  process chain (up to eight levels) and falling back to `$SHELL`. Launchers named like the running
  executable are skipped: Rokit's generic `~/.rokit/bin/sherpa.exe` shim starts the real tool as a
  child, so the immediate parent alone is not enough. The first real shell ends the walk; an
  unsupported shell (`cmd`, `sh`, `dash`, ...) blocks the inherited fallback so completions are not
  installed for the wrong shell.
* `src/tools/runner.luau` accepts Windows App Execution Aliases as executables when `@std/fs`
  cannot stat their reparse points, so Store-installed `pwsh.exe` is found by `runner.which`.
  PowerShell profile resolution uses the detected shell's flavor and accepts only absolute
  `$PROFILE` paths.
* The interactive `sherpa init` wizard asks whether to install completions for the detected shell.
  `--yes` skips the prompt and leaves the shell profile untouched.
* Scripts are written to `$XDG_CONFIG_HOME/sherpa/completions/` (or `~/.config/sherpa/completions/`)
  for bash, zsh and PowerShell. Fish uses its auto-loaded `fish/completions/sherpa.fish`.
* bash, zsh and PowerShell get one `# >>> sherpa completions >>>` block in their profile (`.bashrc`
  or an existing bash startup file, `$ZDOTDIR/.zshrc`/`~/.zshrc`, and `$PROFILE`). Re-running
  replaces the block instead of appending duplicates.
* `docs/COMMANDS.md` documents both the automatic and manual installation paths.

### 17.3 v1.3.0 acceptance criteria

- [ ] Fresh `sherpa init --editor=vscode` nests `rokit.toml`, `.gitignore` and `sourcemap.json`
      under `sherpa.toml` and hides `.vscode` and `.sherpa` through `files.exclude`; existing user
      settings, nesting patterns and exclusions survive a second `sherpa sync`.
- [ ] The interactive wizard detects bash, zsh, fish and PowerShell, offers completion installation
      for the detected shell, writes an idempotent loader/profile, and `--yes` performs no profile
      changes.
- [ ] The init summary mentions what VS Code hides, and the user documentation describes the
      editor presentation settings and both completion installation paths.
- [ ] All quality gates stay green and the release workflow publishes v1.3.0.
