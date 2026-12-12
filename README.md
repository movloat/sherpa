# sherpa

A CLI orchestrator for Luau and Roblox projects: one `sherpa.toml` instead of a zoo of
`default.project.json`, `.darklua.json`, `stylua.toml`, `.luaurc`, `luau-lsp` settings and a
hand-rolled dev pipeline with several parallel watchers.

Written in Luau for the [Lute](https://github.com/luau-lang/lute) runtime and shipped as a single
standalone binary built with `lute compile`.

## Documentation

* [docs/CONCEPT.md](docs/CONCEPT.md) — concept and roadmap
* [docs/AGENT_SPEC.md](docs/AGENT_SPEC.md) — v0.1 technical specification
* [docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md) — release gate

## Installation

Download the binary for your platform from the
[releases page](https://github.com/movloat/sherpa/releases) and put it on your `PATH`.

### bash / zsh

```bash
mkdir -p ~/.local/bin
cp sherpa-linux-x86_64 ~/.local/bin/sherpa
chmod +x ~/.local/bin/sherpa

# current shell only
export PATH="$HOME/.local/bin:$PATH"
# persist it
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc   # or ~/.zshrc
```

### PowerShell

```powershell
New-Item -ItemType Directory -Force "$HOME\bin" | Out-Null
Copy-Item .\sherpa-windows-x86_64.exe "$HOME\bin\sherpa.exe"

# current session only
$env:PATH = "$HOME\bin;$env:PATH"
# persist for the current user
[Environment]::SetEnvironmentVariable(
  "Path",
  [Environment]::GetEnvironmentVariable("Path", "User") + ";$HOME\bin",
  "User"
)
```

Verify the install:

```bash
sherpa --version
sherpa help
```

## Quick start

```bash
# new project: pick a preset in the wizard
sherpa init

# or name the preset directly
sherpa init demo --preset=lute-app

# no prompts, for a script or CI (add --no-install to skip `rokit install`)
sherpa init . --yes --preset=roblox-game --editor=none

cd demo
sherpa dev            # roblox: rojo serve + watcher; lune/lute: rerun the entrypoint
sherpa run -- --flag  # lune/lute only: run the entrypoint once
sherpa build          # roblox: .sherpa/dist (+ .rbxl); lune/lute: compile build.prod.output
sherpa check          # stylua --check + luau-lsp analyze (+ lute check/lint on lute)
sherpa test           # runner from the [test] section
sherpa ci             # pesde install → sync → check → test → build
sherpa doctor         # environment diagnostics; --fix installs the toolchain and re-syncs
```

## Presets

`sherpa init` starts with a preset, and `--preset=<name>` skips the question. Each preset selects
the runtime, the target and the starter test runner:

| Preset | Runtime / target | What you get |
| :--- | :--- | :--- |
| `roblox-game` | `roblox` / `game` | place project: `src/client`, `src/server`, `src/shared`, Rojo tree, `@shared`/`@server`/`@client` aliases |
| `roblox-plugin` | `roblox` / `plugin` | plugin tree built into `.rbxm` |
| `roblox-package` | `roblox` / `package` | `pesde`-ready library (`src/init.luau`) |
| `lune-app` | `lune` / `general` | `src/main.luau`, `@lune/*` types ready |
| `lune-package` | `lune` / `package` | library module, no entrypoint |
| `lute-app` | `lute` / `general` | `src/main.luau`, `@std/*` and `@lute/*` types ready, `lute compile` output |
| `lute-package` | `lute` / `package` | library module |

After the files are written, `sherpa init`:

1. writes `rokit.toml` with the pins the preset needs and runs `rokit install --no-trust-check`
   (`--no-install` skips this step; the trust prompt is skipped because sherpa pins exact versions
   from the official registry — that is what "install everything for me" means);
2. runs `lune setup` / `lute setup` in a scratch directory and merges the resulting `@lune`/`@std`
   aliases into `.luaurc`, so the type checker and luau-lsp resolve them on the first run;
3. downloads `globalTypes.d.luau` and builds the sourcemap for Roblox projects;
4. writes `.vscode/settings.json`, `.vscode/extensions.json` and `.vscode/tasks.json`;
5. `git init` and the first commit (when git is available and configured).

`rokit.toml` is written for the preset, not for Roblox in general: a Lune or Lute project never
installs `rojo`, and a `[test]` runner is pinned alongside the runtime it needs.

## Commands (v0.1)

| Command | Purpose |
| :--- | :--- |
| `sherpa init [dir]` | project creation: presets or the interactive wizard |
| `sherpa sync` | generate/update configs and IDE settings |
| `sherpa dev [--profile=<name>]` | `rojo serve` + watcher (Roblox), or rerun the entrypoint (Lune/Lute) |
| `sherpa build [--profile=<name>]` | one-shot build with a build profile; its `output` comes from `rojo build`, `lune build` or `lute compile` |
| `sherpa run [-- args]` | run the entrypoint once (Lune/Lute) |
| `sherpa task [<name>] [-- args]` | run a `[tasks]` entry, or list the tasks and hooks |
| `sherpa check` | `stylua --check` + `luau-lsp analyze`, plus `lute check`/`lute lint` on Lute |
| `sherpa test [-- args]` | run tests through the configured runner |
| `sherpa ci` | fail-fast pipeline for CI |
| `sherpa doctor [--fix]` | environment diagnostics; `--fix` repairs what it can |
| `sherpa hooks install\|uninstall` | Git `pre-commit` hook |
| `sherpa add\|install\|upgrade` | pass-through to `pesde` with a `sync` post-hook |
| `sherpa <unknown>` | runs `sherpa-<unknown>` from `.sherpa/bin/` or `PATH` |
| `sherpa help [command]` | help for all commands, or for one of them |

## Project tasks (`[tasks]` and `[hooks]`)

Project-specific steps — asset sync, code generation, a bespoke linter — live in `sherpa.toml`
instead of a `Makefile`:

```toml
[tasks]
assets = "asphalt sync"
gen = { cmd = "lute run scripts/gen_types.luau", watch = ["data/**/*.json"] }

[hooks]
pre_build = ["gen"]
post_build = ["notify"]
```

* `sherpa task gen` runs the command line through the platform shell (`cmd /c`, `sh -c`) from the
  project root; arguments after `--` are appended: `sherpa task gen -- --strict`.
* `sherpa task` with no name lists the tasks, their watch globs and which hook uses them.
* Hooks fire automatically: `pre_build`/`post_build` around `sherpa build` and at `sherpa dev` cold
  start, `pre_check` around `sherpa check`, `pre_test` around `sherpa test`. A failing hook stops the
  command with its exit code (`sherpa ci` therefore fails too).
* A task with `watch` globs runs inside `sherpa dev` whenever a matching file changes, *before* the
  rebuild of that batch — so generated code is what Studio or the entrypoint sees. Glob support is
  `*` (one segment), `?` and `**` (any depth).

## Build profiles (`[build.profiles.<name>]`)

`dev` and `prod` are built in; anything else is a named profile that inherits from one of them:

```toml
[build.prod]
minify = true
inline_constants = true
output = "build/prod.rbxl"
define = { DEV = false, ANALYTICS = true }

[build.profiles.staging]
inherits = "prod"
output = "build/staging.rbxl"
define = { DEV = true, ANALYTICS = false }
```

* `sherpa build --profile=staging` writes `.sherpa/darklua.staging.json`, runs darklua with it and
  produces `build/staging.rbxl`.
* `sherpa dev --profile=staging` uses that profile's rules and `define` values in the dev loop.
* `define` merges over the parent: a profile only has to name the flags it changes.
* Every profile is generated by `sync` and every profile is part of the `sherpa.toml` hash, so
  editing one re-runs `sync` on the next command.

## External commands (`sherpa-<name>`)

Anything sherpa does not implement can live in its own binary:

```bash
# .sherpa/bin/sherpa-deploy (or on PATH)
sherpa deploy --place-id 123     # runs sherpa-deploy --place-id 123
```

`sherpa` looks in `.sherpa/bin/` first, then `PATH`; arguments are forwarded verbatim (including
flags sherpa itself would parse), stdio stays attached, and the exit code is propagated — so a CI
job sees the plugin's failure. `sherpa help` lists the plugins it found in an `External commands:`
section.

## What sherpa orchestrates

sherpa is a thin layer over the tools below: it pins them, calls them in the right order and keeps
their configs in sync. It does not reimplement them, and it does not hide them — when something
breaks you get the original tool's output.

| Tool | What sherpa drives it for | Repository | Version |
| :--- | :--- | :--- | :--- |
| **Lute** | the runtime sherpa itself runs on, the `lute check`/`lute lint` gates of a Lute project, and `lute compile` | [luau-lang/lute](https://github.com/luau-lang/lute) | `1.0.1-nightly.20261210` |
| **Lune** | `lune run` for `sherpa run`/`dev`, `lune setup` for editor types, `lune build` for a standalone binary | [lune-org/lune](https://github.com/lune-org/lune) | `0.10.5` |
| **Rojo** | `rojo serve` for live sync into Studio, `rojo build` for `.rbxl`/`.rbxm`, `rojo sourcemap` for `require` conversion | [rojo-rbx/rojo](https://github.com/rojo-rbx/rojo) | `7.7.1` |
| **darklua** | rewrites `require("@shared/…")` into Roblox instance lookups, injects `define` values, inlines constants and minifies the prod build | [seaofvoices/darklua](https://github.com/seaofvoices/darklua) | `0.19.0` |
| **StyLua** | formatting, and the `stylua --check` gate inside `sherpa check` / `sherpa ci` | [JohnnyMorganz/StyLua](https://github.com/JohnnyMorganz/StyLua) | `2.6.0` |
| **luau-lsp** | `luau-lsp analyze` type checking, plus `globalTypes.d.luau` typedefs for Roblox projects | [JohnnyMorganz/luau-lsp](https://github.com/JohnnyMorganz/luau-lsp) | `1.70.1` |
| **pesde** | dependencies: `sherpa add/install/upgrade` wrap `pesde` and refresh the generated configs afterwards | [pesde-pkg/pesde](https://github.com/pesde-pkg/pesde) | `0.7.6` |
| **rokit** | the pin list itself — `rokit.toml` is generated so a fresh clone resolves the same toolchain, and `sherpa init` runs `rokit install` | [rojo-rbx/rokit](https://github.com/rojo-rbx/rokit) | `1.2.0` |
| **Git** | the `pre-commit` hook that runs `sherpa check`, and the first commit after `sherpa init` | [git-scm.com](https://git-scm.com) | any |

The language itself: [luau-lang/luau](https://github.com/luau-lang/luau).

`rokit.toml` (written by `sherpa init` / `sherpa sync`) pins only what the preset uses:

| Preset | Pinned |
| :--- | :--- |
| all runtimes | `stylua`, `luau-lsp` |
| `roblox` | + `rojo`, `darklua` |
| `lune` | + `lune` |
| `lute` | + `lute` |
| any (`[test].runner`) | + `lune`, `lute` or nothing for `rocale` |

`pesde`, `rokit` and `git` are expected on `PATH` and installed by you — `sherpa doctor` reports the
versions it finds. `pesde` is deliberately not pinned: rokit would ask for trust on every install,
and the package manager also works outside a project (`pesde self install`).

Files sherpa owns, so you do not hand-maintain them:

* `default.project.json` — the Rojo tree (`ReplicatedStorage.Packages` is linked automatically once
  `roblox_packages/` exists, so `sherpa add` needs no follow-up command);
* `.luaurc` — aliases from `[aliases]`, `languageMode` from `[check].strict`, package directories,
  and the `@lune`/`@std` aliases the runtime typedef setup produces;
* `stylua.toml`, and `.sherpa/darklua.<profile>.json` for `dev`, `prod` and every named profile;
* `.sherpa/build.project.json` and `.sherpa/dev.project.json` — the build and dev-server trees;
* `.sherpa/state.json` — the config hash that decides whether `sync` has to run again;
* `.gitignore` block, `rokit.toml`, `pesde.toml` (only when missing), `sourcemap.json`,
  `.sherpa/globalTypes.d.luau`;
* `.vscode/settings.json`, `.vscode/extensions.json`, `.vscode/tasks.json`.

A `rokit.toml` that sherpa generated carries a `# sherpa-managed` marker and is regenerated on every
`sync`, so switching presets drops tools the project no longer needs. Remove the marker and sherpa
only adds the pins a hand-written file is missing.

## Configuration (`sherpa.toml`)

One file describes the project; everything else is generated from it.

```toml
[project]
name = "demo"
runtime = "roblox"          # roblox | lune | lute
target = "game"             # roblox: game | plugin | package; lune/lute: general | package
src = "src"
entry = "src/main.luau"     # lune/lute entrypoint for run/dev/build (default: src/main.luau)

[aliases]
shared = "src/shared"       # -> .luaurc alias, used as require("@shared/…")
server = "src/server"

[editor]
type = "vscode"             # vscode | zed | neovim | none
nesting = true              # fileNesting in .vscode/settings.json
extensions = true           # write .vscode/extensions.json
tasks = true                # write .vscode/tasks.json

[build.dev]
sourcemap = true            # refresh sourcemap.json on every dev cold start

[build.prod]
minify = true
inline_constants = true
output = "build/game.rbxl"  # optional: rojo build / lune build / lute compile target

[build.prod.define]
DEV = false                 # injected as a global by darklua

[build.profiles.staging]    # named profile, inherits prod unless it says otherwise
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
strict = true               # languageMode = "strict" in .luaurc
format = true               # include the stylua --check step
lute = true                 # run lute check + lute lint (lute runtime only)

[tools.stylua]
column_width = 120          # any stylua option, merged over sherpa's defaults

[tools.darklua]
extra_rules = [{ rule = "remove_comments" }]

[tools.rojo]
port = 34872                # rojo serve port
```

| Section | Keys | Default | What it changes |
| :--- | :--- | :--- | :--- |
| `[project]` | `name`, `runtime`, `target`, `src`, `entry` | `runtime` and `name` required, `target` defaults per runtime, `src = "src"`, `entry = "src/main.luau"` | project identity, which template `init` scaffolds, which pipeline runs, and the entrypoint of `run`/`dev`/`build` |
| `[aliases]` | `name = "path"` | empty | `.luaurc` aliases, `require("@name/…")`, and the `require` rewrite darklua performs |
| `[editor]` | `type`, `nesting`, `extensions`, `tasks` | `none`, `true`, `true`, `true` | the `.vscode/` files sherpa writes (Zed/Neovim are accepted but warn until v0.2) |
| `[build.dev]` | `sourcemap` | `true` | whether `sherpa dev` refreshes `sourcemap.json` at cold start (a missing file is always generated) |
| `[build.prod]` | `minify`, `inline_constants`, `define`, `output` | `true`, `true`, `{}`, unset | darklua prod rules (Roblox) and the artifact produced by `rojo build` / `lune build` / `lute compile` |
| `[build.profiles.<name>]` | `inherits`, `minify`, `inline_constants`, `sourcemap`, `define`, `output` | `inherits = "prod"` | an extra build: `sherpa build --profile=<name>` generates `.sherpa/darklua.<name>.json` and produces that profile's `output`; `define` merges over the parent |
| `[tasks]` | `<name> = "command"` or `{ cmd, watch }` | empty | `sherpa task <name>`; a task with `watch` globs also runs in `sherpa dev` when a matching file changes |
| `[hooks]` | `pre_build`, `post_build`, `pre_check`, `pre_test` | empty | task names to run around `build`, `check` and `test`; a failing hook fails the command |
| `[test]` | `runner`, `entrypoint` | section absent | what `sherpa test` executes, and which runtime `rokit.toml` pins |
| `[check]` | `strict`, `format`, `lute` | `true`, `true`, `true` | `.luaurc` `languageMode`, whether formatting is part of the gate, and the Lute-native gates |
| `[tools.stylua]` | `column_width`, `line_endings`, `indent_type`, `indent_width`, `quote_style`, `call_parentheses`, `collapse_simple_statement` | `{}` | merged over the defaults in `stylua.toml` |
| `[tools.darklua]` | `extra_rules` | `{}` | appended to every darklua profile |
| `[tools.rojo]` | `port` | `34872` | `rojo serve --port` during `sherpa dev` |

`name` is also slugified into the pesde package name (`My Game` -> `my_game/my_game`), and
`sherpa.toml` is hashed into `.sherpa/state.json` — edit it and the next command re-runs `sync`.

`[build.prod]` minification applies to the Roblox pipeline only: darklua converts `require` calls
there. Lune and Lute resolve `.luaurc` aliases themselves, so `sherpa build` hands the sources to
`lune build` / `lute compile` and skips the darklua step.

## Building from source

Requires [rokit](https://github.com/rojo-rbx/rokit); the whole toolchain is pinned in
[rokit.toml](rokit.toml):

```bash
rokit install          # lute, stylua, darklua, luau-lsp, rojo
lute setup             # @std/* and @lute/* typedefs for luau-lsp
lute check src tests   # strict type checking
lute lint src tests    # linter
stylua --check src tests
lute run tests/run.luau
mkdir -p build && lute compile src/main.luau --output build/sherpa
```

## Vendored code

`vendor/batteries/` is a snapshot of the `batteries` library from the Lute repository (MIT).
Details and re-sync instructions: [vendor/NOTICE.md](vendor/NOTICE.md).

## License

[MIT](LICENSE). Vendored Lute code is covered by its own MIT license —
see [vendor/LICENSE.lute](vendor/LICENSE.lute).
