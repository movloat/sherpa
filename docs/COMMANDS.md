# sherpa commands

Every command works from anywhere inside a project: sherpa walks up until it finds `sherpa.toml`.
Commands that need generated files first call the same check as `sync`, so editing `sherpa.toml` or
installing a package refreshes `.luaurc`, Rojo projects, IDE files and tool pins before the command
runs.

| Command | Purpose |
| :--- | :--- |
| `sherpa init [dir]` | Create a project from a preset or the interactive wizard. |
| `sherpa sync` | Generate/update configs, tool pins, typedefs and IDE files. |
| `sherpa dev [--profile=<name>]` | Watch `src/`: `rojo serve` + darklua for Roblox, rerun the entrypoint for Lune/Lute. |
| `sherpa build [--profile=<name>] [--dev]` | Build with a profile; its `output` becomes the artifact. |
| `sherpa run [-- args...]` | Run the entrypoint once on Lune/Lute. |
| `sherpa task [<name>] [-- args...]` | Run a `[tasks]` command, or list tasks and hooks. |
| `sherpa check` | Formatting, type checking and Lute-native checks. |
| `sherpa test [-- args...]` | Run the `[test]` entrypoint with the configured runner. |
| `sherpa ci` | Fail-fast `pesde install` -> `sync` -> `check` -> `test` -> `build`. |
| `sherpa doctor [--fix]` | Environment and config diagnostics; `--fix` repairs first. |
| `sherpa hooks install\|uninstall` | Manage the Git `pre-commit` block that runs `sherpa check`. |
| `sherpa add\|install\|upgrade` | Pass through to `pesde`, then refresh derived configs. |
| `sherpa metadata [--format-version=1]` | Print normalized project metadata as deterministic JSON. |
| `sherpa <name>` | External command: run `sherpa-<name>` from `.sherpa/bin/` or `PATH`, with `SHERPA_*` context. |
| `sherpa help [command]` | Command overview, or syntax and details for one command. |

Global flags: `--version`, `--help`, `--no-color` (or `NO_COLOR`). `--dev` on `dev`/`build` remains
an alias for `--profile=dev`.

## `sherpa init [dir]`

Options: `--preset=<name>`, `--runtime=<runtime>`, `--target=<target>`, `--test=<runner>`,
`--editor=<editor>`, `--name=<name>`, `--yes`, `--force`, `--no-install`.

Seven presets exist: `roblox-game`, `roblox-plugin`, `roblox-package`, `lune-app`, `lune-package`,
`lute-app`, `lute-package`. `--preset` selects the runtime, target and default test runner; an
explicit `--runtime` must match the preset. The interactive flow starts with the preset menu whose
last entry is `custom` (runtime/target/test-runner prompts). `--test` refuses `rocale` outside
Roblox. `--yes` skips prompts; `--force` overwrites an existing `sherpa.toml`.

Order of operations:

1. Resolve preset/runtime/target/test runner and write `sherpa.toml`.
2. Scaffold the template files (`src/...`), and `tests/run.luau` when a test runner is selected.
3. Write `rokit.toml` if it does not exist.
4. Run `rokit install --no-trust-check` unless `--no-install` is passed.
5. Run `sync`: generate `.luaurc`, formatting/darklua/Rojo configs, typedefs, `pesde.toml`,
   `.gitignore`, editor files and tool pins.
6. If the project is not already inside a Git repository, run `git init` and create the first commit
   when a git identity is configured. An existing repository (including a parent repository) is
   left untouched and no automatic commit is made.

`--test=rocale` adds a commented `[tools.rocale]` skeleton to `sherpa.toml`; fill in the Open Cloud
IDs before running `sherpa test`.

## `sherpa sync`

Flag: `--force-rojo` regenerates `default.project.json` even when one already exists.

Order of operations:

1. Ensure `.sherpa/` exists.
2. Run the runtime typedef generator in `.sherpa/typedefs`: `lune setup` for Lune,
   `lute setup --with-luaurc` for Lute. The resulting aliases are merged into `.luaurc`.
3. Write `.luaurc`, `stylua.toml`, and `.sherpa/darklua.<profile>.json` for every profile.
4. For Roblox: write `default.project.json` when missing (or forced), link existing package
   directories into it, and derive `.sherpa/build.project.json` and `.sherpa/dev.project.json`.
5. Update the `# sherpa` block in `.gitignore`.
6. Regenerate a managed `rokit.toml`, or add missing pins to a hand-written one.
7. Generate `pesde.toml` if missing; repair an invalid package name or missing `[indices] default`.
8. Download `.sherpa/globalTypes.d.luau` for Roblox when it is missing (soft warning on network
   failure).
9. Patch VS Code files when `editor.type` is `vscode`.
10. Store the config hash and version in `.sherpa/state.json`.

## `sherpa dev [--profile=<name>]`

1. Ensure generated files are current.
2. Run `[hooks].pre_build` tasks; a failure stops dev mode.
3. Cold start: for Roblox, clean `.sherpa/dist-dev`, refresh `.sherpa/dev.project.json`, refresh
   `sourcemap.json` when the dev profile's `sourcemap` is enabled or the file is missing, then run
   darklua into `.sherpa/dist-dev`. Lune/Lute have no cold-start preprocessing.
4. Start the watcher (80 ms debounce, serialized rebuilds) on `src/`, `sherpa.toml`,
   `default.project.json` (Roblox) and the directories of watched task globs.
5. Roblox: start `rojo serve .sherpa/dev.project.json --port <tools.rojo.port>` in the background.
   Lune/Lute: run the entrypoint once, then rerun it when a source file or the entrypoint changes.
6. On a change batch, watched tasks that match the changed files run first (a failure skips that
   rebuild). Then Roblox reruns `rojo sourcemap` for renames and darklua; Lune/Lute rerun the
   entrypoint only if a file under `src/` (or the entrypoint) changed.
7. `SIGINT`/`SIGTERM`/`SIGBREAK` stop the watcher and shut down cleanly.

`post_build` hooks are not part of dev mode; they run after `sherpa build` only.

## `sherpa build [--profile=<name>] [--dev]`

Default profile is `prod`. `--profile` accepts `dev`, `prod` or any `[build.profiles.<name>]`.

1. Ensure generated files are current.
2. Run `[hooks].pre_build`.
3. Roblox: clean `.sherpa/dist`, refresh `.sherpa/build.project.json`, run `rojo sourcemap`, then
   darklua with the selected profile into `.sherpa/dist`. If the profile has `output`, run
   `rojo build .sherpa/build.project.json -o <output>`.
4. Lune: if `output` is set, `lune build <project.entry> -o <output>` (the standalone binary only
   works for single-file entrypoints; sherpa warns). Lute: `lute compile <project.entry> --output
   <output>`.
5. Run `[hooks].post_build`; its exit code becomes the command's exit code.

The artifact path is the selected profile's `output`. Without `output`, Roblox builds leave the
darklua tree in `.sherpa/dist`; Lune/Lute report that there is nothing to pre-process.

## `sherpa run [-- args...]`

Lune and Lute only. Ensures generated files are current, then runs the project entrypoint with
`lune run` or `lute run`. Everything after `--` is forwarded. Roblox projects have no local
entrypoint; use `sherpa dev` or `sherpa build`.

## `sherpa task [<name>] [-- args...]`

Without a name, prints the `[tasks]` table with watch globs and the `[hooks]` that reference each
task. With a name, runs its command line through the platform shell (`cmd /c` on Windows, `sh -c`
elsewhere) from the project root. Arguments after `--` are appended with conservative quoting.

## `sherpa check`

1. Ensure generated files are current.
2. Run `[hooks].pre_check`.
3. Roblox only: if `sourcemap.json` is missing, try `rojo sourcemap` (a failure is a warning).
4. `stylua --check <project.src>` when `[check].format` is true.
5. `luau-lsp analyze <project.src>` with platform/sourcemap/global types flags appropriate for the
   runtime.
6. Lute runtime, `[check].lute` true and Lute available: `lute check <project.src>` and
   `lute lint <project.src>` (both are reported as separate rows).

All rows are reported together; the exit code is 1 if any row failed.

## `sherpa test [-- args...]`

1. Ensure generated files are current.
2. Run `[hooks].pre_test`.
3. Require `[test]` with `runner` and `entrypoint`.
4. Build the runner command:
   * `lune`: `lune run <entrypoint> [args...]`
   * `lute`: `lute <entrypoint> [args...]`
   * `rocale`: `rocale-cli run --script <entrypoint>` plus options from `[tools.rocale]`, then
     `[args...]`.
5. Run with inherited stdio and return the runner's exit code.

For `rocale`:

* `[project].runtime` must be `roblox`;
* `[tools.rocale]` must exist and must provide `universe_id` and `place_id` to run;
* other launch options are added from `[tools.rocale]` (`load_project`/`load_place`/`load_version`,
  `output`, `timeout`, `poll_interval`, `lua_globals`, `binary_output`, `verbose`; see
  [CONFIG.md](CONFIG.md));
* the API key comes from `ROBLOX_API_KEY`, or from `--apiKey <key>` after `--`;
* rocale-cli is pinned as `Roblox/rocale-cli@0.1.3` when it is the selected test runner.

## `sherpa ci`

Strictly sequential and fail-fast:

1. If `pesde.toml` exists and `pesde` is available: `pesde install --locked` when `pesde.lock` exists,
   otherwise `pesde install`.
2. `sherpa sync`.
3. `sherpa check` (including `pre_check`).
4. `sherpa test` when `[test]` is configured (including `pre_test`).
5. `sherpa build` with the `prod` profile (including `pre_build`/`post_build`).

The first failing step's exit code is returned.

## `sherpa doctor [--fix]`

Without `--fix`, nothing on disk changes. With `--fix`, it first runs `rokit install
--no-trust-check` when `rokit` and `rokit.toml` exist, then `sync`.

Checks, in order:

* `sherpa.toml` is readable;
* `git` (warning if missing);
* every tool pinned for the current preset (listed in `toolchain.doctorTools`), including the
  runtime, core tools and the selected test runner;
* `pesde` (expected on `PATH`, not pinned);
* `rokit` and `rokit.toml`;
* Rojo Studio plugin for Roblox, or a skip row for other runtimes;
* test runner binary, and for `rocale` the `[tools.rocale]` IDs and `ROBLOX_API_KEY`;
* `.luaurc`, the runtime typedef alias, `.sherpa/globalTypes.d.luau` (Roblox), package linking in
  `default.project.json` (Roblox);
* `.sherpa/state.json` freshness;
* editor settings validity.

It returns 1 if any row failed.

## `sherpa hooks install|uninstall`

Resolves the Git hooks directory, then adds/removes a marked block:

```sh
# >>> sherpa hook >>>
sherpa check || exit 1
# <<< sherpa hook <<<
```

Other hook content is left untouched. On Unix the hook file is made executable.

## `sherpa add|install|upgrade`

Passes the subcommand and its arguments straight to `pesde` with inherited stdio, from the project
root. A failed pesde call returns its exit code immediately.

On success, sherpa:

1. refreshes generated files when the state hash changed (the hash includes package-directory
   presence, so a new `roblox_packages/`, `roblox_server_packages/` or `luau_packages/` triggers a
   sync and `.luaurc` package aliases appear);
2. for Roblox, links existing package directories into `default.project.json`;
3. for Roblox, regenerates `sourcemap.json` (warning on failure).

`pesde` is deliberately unpinned in `rokit.toml`; install it with `pesde self install` or
`rokit add pesde-pkg/pesde`. See [CONFIG.md](CONFIG.md) for the generated `pesde.toml` structure.

## `sherpa metadata [--format-version=1]`

Prints the normalized project state as deterministic JSON (sorted object keys) and exits 0. The
current output contract is `format_version: 1`; an unknown `--format-version` is a usage error.

The document contains:

* `project`, `aliases`, `editor`, `build`, `tasks`, `hooks`, `test`, `check` and `tools` with
  defaults applied; `build.dev`, `build.prod` and every named profile are already resolved through
  `inherits`;
* `plugins` — every raw `[plugins.<name>]` table from `sherpa.toml`;
* `paths` — absolute paths to the project root, manifest, `.sherpa/`, sources, entrypoint,
  `sourcemap.json`, build/dev project files, `globalTypes.d.luau`, `state.json` and the three
  package directories.

```
$ sherpa metadata --format-version=1 | jq '.paths.sourcemap'
"C:/work/demo/sourcemap.json"
```

## `sherpa <name>` (external commands)

If a command is not built in, sherpa looks for `sherpa-<name>` in `.sherpa/bin/` and then `PATH`
(with `.exe`, `.cmd`, `.bat`, `.com` candidates on Windows). It forwards the raw argument tail,
keeps stdio attached, leaves the working directory at the caller's directory and propagates the exit
code. `sherpa help` lists discovered plugins under `External commands:`.

When a valid project is found, sherpa also injects read-only context as environment variables:

| Variable | Value |
| :--- | :--- |
| `SHERPA_MANIFEST_PATH` | Absolute path to `sherpa.toml`. |
| `SHERPA_PROJECT_ROOT` | Absolute project root. |
| `SHERPA_PROJECT_NAME` | Normalized `[project].name`. |
| `SHERPA_RUNTIME` | `roblox`, `lune` or `lute`. |
| `SHERPA_TARGET` | `game`, `plugin`, `package` or `general`. |
| `SHERPA_SRC_DIR` | Absolute `[project].src` path. |
| `SHERPA_ENTRY` | Absolute `[project].entry` path. |
| `SHERPA_CACHE_DIR` | Absolute `.sherpa/` directory. |
| `SHERPA_SOURCEMAP_PATH` | Absolute `sourcemap.json` path (Roblox runtime only). |
| `SHERPA_BIN` | Absolute path of the invoking executable. |
| `SHERPA_SYNC_NEEDED` | `1` when generated files are stale or missing, otherwise `0`. |
| `SHERPA_PLUGIN_CONFIG` | JSON object from `[plugins.<name>]` for this plugin; `{}` if absent. |

The variables are a snapshot, not a lock: run `sherpa sync` when `SHERPA_SYNC_NEEDED=1` before
relying on generated files. `SHERPA_PLUGIN_CONFIG` is untrusted plugin-owned data; parse it as JSON
and validate its schema in the plugin. Plugins are ordinary processes with the user's permissions
and are not sandboxed.

Outside a project (or when `sherpa.toml` cannot be loaded) an external command from `PATH` still
runs, but project-specific variables are not injected. `sherpa metadata` exposes the same context as
JSON; see [CONFIG.md](CONFIG.md#pluginsname) for the `[plugins.<name>]` config section.

## `sherpa help [command]`

Prints the command list and flags, or one command's usage and details. `--help` is equivalent.

## Tools sherpa drives

| Tool | Role | Version |
| :--- | :--- | :--- |
| **Lute** | Runtime sherpa runs on; `lute check`/`lute lint` gates, `lute setup` types, `lute compile` | `1.0.1-nightly.20261210` |
| **Lune** | `lune run`, `lune setup` types, `lune build` | `0.10.5` |
| **Rojo** | `rojo serve`, `rojo build`, `rojo sourcemap` | `7.7.1` |
| **darklua** | require conversion, defines, constant folding, minification | `0.19.0` |
| **StyLua** | formatting and the `stylua --check` gate | `2.6.0` |
| **luau-lsp** | type analysis and Roblox global typedefs | `1.70.1` |
| **pesde** | dependency management | `0.7.6` (PATH tool) |
| **rokit** | toolchain pins and installation | `1.2.0` (PATH tool) |
| **rocale-cli** | Open Cloud test runner for Roblox projects | `0.1.3` |
| **Git** | `pre-commit` hook and initial commit | any |

`sherpa init` / `sync` writes `rokit.toml` with only what the preset needs: `stylua` and `luau-lsp`
everywhere; `rojo` + `darklua` for Roblox; `lune` for Lune; `lute` for Lute; plus the selected test
runner (`lute`, `lune` or `rocale-cli`). `pesde` is never pinned.
