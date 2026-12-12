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
# new project (interactive)
sherpa init

# new project in a script or CI (no prompts)
sherpa init . --yes --name=demo --runtime=roblox --target=game --editor=none

cd demo
sherpa dev            # cold start + rojo serve + src/ watcher
sherpa build          # prod build into .sherpa/dist (+ .rbxl when build.prod.output is set)
sherpa check          # stylua --check + luau-lsp analyze
sherpa test           # runner from the [test] section
sherpa ci             # pesde install → sync → check → test → build
sherpa doctor         # environment diagnostics
```

## Commands (v0.1)

| Command | Purpose |
| :--- | :--- |
| `sherpa init` | guided project creation |
| `sherpa sync` | generate/update configs and IDE settings |
| `sherpa dev` | cold start + `rojo serve` + `src/` watcher |
| `sherpa build [--dev]` | one-shot build (`darklua`, plus `rojo build` for `roblox`) |
| `sherpa check` | `stylua --check` + `luau-lsp analyze` |
| `sherpa test [-- args]` | run tests through the configured runner |
| `sherpa ci` | fail-fast pipeline for CI |
| `sherpa doctor` | environment diagnostics |
| `sherpa hooks install\|uninstall` | Git `pre-commit` hook |
| `sherpa add\|install\|upgrade` | pass-through to `pesde` with a `sync` post-hook |
| `sherpa help [command]` | help for all commands, or for one of them |

## What sherpa orchestrates

sherpa is a thin layer over the tools below: it pins them, calls them in the right order and keeps
their configs in sync. It does not reimplement them, and it does not hide them — when something
breaks you get the original tool's output.

| Tool | What sherpa drives it for | Repository | Version |
| :--- | :--- | :--- | :--- |
| **Lute** | the runtime sherpa itself runs on; `lute compile` turns it into one standalone binary | [luau-lang/lute](https://github.com/luau-lang/lute) | `1.0.1-nightly.20261210` |
| **Rojo** | `rojo serve` for live sync into Studio, `rojo build` for `.rbxl`/`.rbxm`, `rojo sourcemap` for `require` conversion | [rojo-rbx/rojo](https://github.com/rojo-rbx/rojo) | `7.7.1` |
| **darklua** | rewrites `require("@shared/…")` into Roblox instance lookups, injects `define` values, inlines constants and minifies the prod build | [seaofvoices/darklua](https://github.com/seaofvoices/darklua) | `0.19.0` |
| **StyLua** | formatting, and the `stylua --check` gate inside `sherpa check` / `sherpa ci` | [JohnnyMorganz/StyLua](https://github.com/JohnnyMorganz/StyLua) | `2.6.0` |
| **luau-lsp** | `luau-lsp analyze` type checking, plus `globalTypes.d.luau` typedefs for Roblox projects | [JohnnyMorganz/luau-lsp](https://github.com/JohnnyMorganz/luau-lsp) | `1.70.1` |
| **pesde** | dependencies: `sherpa add/install/upgrade` wrap `pesde` and refresh the generated configs afterwards | [pesde-pkg/pesde](https://github.com/pesde-pkg/pesde) | `0.7.6` |
| **rokit** | the pin list itself — `rokit.toml` is generated so a fresh clone resolves the same toolchain | [rojo-rbx/rokit](https://github.com/rojo-rbx/rokit) | `1.2.0` |
| **Git** | the `pre-commit` hook that runs `sherpa check`, and the first commit after `sherpa init` | [git-scm.com](https://git-scm.com) | any |

The language itself: [luau-lang/luau](https://github.com/luau-lang/luau).

`rokit.toml` (written by `sherpa init` / `sherpa sync`) pins **Rojo**, **darklua**, **StyLua** and
**luau-lsp** for the project; Lute is part of this repository's own toolchain. `pesde`, `rokit` and
`git` are expected on `PATH` and installed by you — `sherpa doctor` reports the versions it finds.

Files sherpa owns, so you do not hand-maintain them:

* `default.project.json` — the Rojo tree (`ReplicatedStorage.Packages` is linked once
  `roblox_packages/` exists);
* `.luaurc` — aliases from `[aliases]`, `languageMode` from `[check].strict`, package directories;
* `stylua.toml`, `.sherpa/darklua.dev.json`, `.sherpa/darklua.prod.json`;
* `.sherpa/build.project.json` and `.sherpa/dev.project.json` — the build and dev-server trees;
* `.sherpa/state.json` — the config hash that decides whether `sync` has to run again;
* `.gitignore` block, `rokit.toml`, `pesde.toml` (only when missing), `sourcemap.json`,
  `.sherpa/globalTypes.d.luau`, and the `.vscode/settings.json` patch.

## Configuration (`sherpa.toml`)

One file describes the project; everything else is generated from it.

```toml
[project]
name = "demo"
runtime = "roblox"          # roblox | lune | lute
target = "game"             # roblox: game | plugin | package; lune/lute: general | package
src = "src"

[aliases]
shared = "src/shared"       # -> .luaurc alias, used as require("@shared/…")
server = "src/server"

[editor]
type = "vscode"             # vscode | zed | neovim | none
nesting = true              # fileNesting in .vscode/settings.json

[build.dev]
sourcemap = true            # refresh sourcemap.json on every dev cold start

[build.prod]
minify = true
inline_constants = true
output = "build/game.rbxl"  # optional: also run `rojo build` into this file

[build.prod.define]
DEV = false                 # injected as a global by darklua

[test]
runner = "lute"             # lune | lute | rocale
entrypoint = "tests/run.luau"

[check]
strict = true               # languageMode = "strict" in .luaurc
format = true               # include the stylua --check step

[tools.stylua]
column_width = 120          # any stylua option, merged over sherpa's defaults

[tools.darklua]
extra_rules = [{ rule = "remove_comments" }]

[tools.rojo]
port = 34872                # rojo serve port
```

| Section | Keys | Default | What it changes |
| :--- | :--- | :--- | :--- |
| `[project]` | `name`, `runtime`, `target`, `src` | `runtime` and `name` required, `target` defaults per runtime, `src = "src"` | project identity, which template `init` scaffolds and which pipeline runs |
| `[aliases]` | `name = "path"` | empty | `.luaurc` aliases, `require("@name/…")`, and the `require` rewrite darklua performs |
| `[editor]` | `type`, `nesting` | `none`, `true` | the `.vscode/settings.json` patch (Zed/Neovim are accepted but warn until v0.2) |
| `[build.dev]` | `sourcemap` | `true` | whether `sherpa dev` refreshes `sourcemap.json` at cold start (a missing file is always generated) |
| `[build.prod]` | `minify`, `inline_constants`, `define`, `output` | `true`, `true`, `{}`, unset | darklua prod rules and the optional `rojo build` target |
| `[test]` | `runner`, `entrypoint` | section absent | what `sherpa test` executes |
| `[check]` | `strict`, `format` | `true`, `true` | `.luaurc` `languageMode` and whether formatting is part of the gate |
| `[tools.stylua]` | `column_width`, `line_endings`, `indent_type`, `indent_width`, `quote_style`, `call_parentheses`, `collapse_simple_statement` | `{}` | merged over the defaults in `stylua.toml` |
| `[tools.darklua]` | `extra_rules` | `{}` | appended to both darklua profiles |
| `[tools.rojo]` | `port` | `34872` | `rojo serve --port` during `sherpa dev` |

`name` is also slugified into the pesde package name (`My Game` -> `my_game/my_game`), and
`sherpa.toml` is hashed into `.sherpa/state.json` — edit it and the next command re-runs `sync`.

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
