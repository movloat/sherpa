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
