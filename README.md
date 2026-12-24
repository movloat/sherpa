<div align="center">
  <img src="docs/img/logo.svg" alt="Sherpa Logo" width="120">
  <h1>Sherpa</h1>
  <p><strong>Project and pipeline orchestrator for the Luau programming language</strong></p>


  <p>
    <img src="https://img.shields.io/badge/language-Luau-2563EB?style=flat-square&logo=luau&logoColor=white" alt="Luau">
    <img src="https://img.shields.io/badge/runtimes-Roblox%20%7C%20Lune%20%7C%20Lute-1e293b?style=flat-square" alt="Runtimes">
    <img src="https://img.shields.io/github/v/release/movloat/sherpa?style=flat-square&color=2e65b0" alt="Version">
    <img src="https://img.shields.io/github/license/movloat/sherpa?style=flat-square&color=2e65b0" alt="License">
  </p>
</div>



Sherpa replaces manual glue scripts and fragmented tool configs with a single `sherpa.toml` and command line interface (CLI) across **Roblox**, **Lune**, and **Lute**.
 > *Think of it as **Cargo** in ergonomics and **Vite** under the hood, tailored for **Luau**'s specifics.*

* [Why Sherpa?](#why-sherpa)
* [Quick Start](#quick-start)
* [Configuration (`sherpa.toml`)](#configuration-sherpatoml)
* [Installation](#installation)
* [Documentation](#documentation)

---

## Why Sherpa?

**Orchestrates your entire toolchain:**
`Rojo` · `Darklua` · `StyLua` · `luau-lsp` · `pesde` · `Rokit` · `Lune` · `Lute` · `rocale-cli` · `Git` · `Editor`

Existing tools solve isolated problems—installing binaries, fetching packages, or defining Luau aliases—leaving you to wire up configs, watchers, and IDE settings by hand. Sherpa connects the whole stack and adds workflow features you won't even find in Cargo:

* **One config, zero boilerplate:** Edit `sherpa.toml` and Sherpa generates `.luaurc`, `stylua.toml`, `default.project.json`, Darklua rules, and `rokit.toml` pins automatically.
* **Race-free dev pipeline (`sherpa dev`):** Runs steps in strict sequence (`file change` → watched tasks → `rojo sourcemap` → `darklua` → `rojo serve`) so your build never serves half-processed files.
* **Built-in task runner & file watchers:** Define `[tasks]` with `watch` globs and lifecycle `[hooks]` (`pre_build`, `post_build`, `pre_check`, `pre_test`) right inside `sherpa.toml`—no external Makefiles or task runners needed.
* **Composable build profiles:** Inherit and override build settings (`[build.profiles.staging]` with `inherits = "prod"`), injecting custom `define` constants and outputting per-profile artifacts.
* **Automatic IDE & package wiring:** Installing a `pesde` package (`sherpa add`) automatically links `roblox_packages` into Rojo, updates `.luaurc` aliases, syncs runtime typedefs (`Lune`/`Lute`/`Roblox`), and nests generated clutter under `sherpa.toml` in VS Code while hiding `.vscode` and `.sherpa` from the Explorer.
* **Editor-grade config and shell completions:** `sherpa sync` generates `.sherpa/sherpa.schema.json` for `sherpa.toml`, wires it into VS Code's Even Better TOML settings and recommends the extension, while `sherpa init` writes the `#:schema` directive for Taplo-enabled editors. `sherpa completions <bash|zsh|fish|powershell>` adds dynamic completion for project tasks and build profiles, and the interactive `sherpa init` wizard can install it for the current shell; mistyped commands and tasks get a `Did you mean ...?` hint.
* **Language-agnostic plugin system:** Drop any executable named `sherpa-<name>` into `.sherpa/bin/` or `PATH` to extend the CLI with full `SHERPA_*` project context and deterministic `sherpa metadata` JSON.

---

## Quick Start

```bash
# 1. Create a project (presets: roblox-game, roblox-plugin, roblox-package, lune-app, lute-app, etc.)
sherpa init my-game
cd my-game

# 2. Start dev mode (Rojo + Darklua watcher on Roblox; auto-rerun on Lune/Lute)
sherpa dev

# 3. Run formatting, type-checking, and tests
sherpa check
sherpa test

# 4. Build a production artifact (.rbxl / .rbxm / standalone binary)
sherpa build
```

---

## Configuration (`sherpa.toml`)

```toml
[project]
name = "my-game"
runtime = "roblox"          # "roblox" | "lune" | "lute"
target = "game"             # "game" | "plugin" | "package" | "general"

[aliases]
shared = "src/shared"
server = "src/server"
client = "src/client"

[build.prod]
minify = true
inline_constants = true
define = { DEV = false }
output = "build/game.rbxl"

[build.profiles.staging]
inherits = "prod"
output = "build/staging.rbxl"
define = { DEV = true }

[tasks]
gen = { cmd = "lute run scripts/gen.luau", watch = ["data/**/*.json"] }

[hooks]
pre_build = ["gen"]

[test]
runner = "lute"             # "lune" | "lute" | "rocale"
entrypoint = "tests/run.luau"

[editor]
type = "vscode"             # auto-configures extensions, tasks, nesting, and hidden folders

[tools]
stylua = "JohnnyMorganz/stylua@2.6.0"
rojo = "rojo-rbx/rojo@7.7.1"

[packages.dependencies]
signal = { name = "acme/signal", version = "^1.0.0" }
```

---

## Installation

### Rokit (Recommended)
```bash
rokit add --global movloat/sherpa
```

### WinGet (Windows) — pending moderation
The initial `movloat.sherpa` manifest is still awaiting moderation in
[microsoft/winget-pkgs#509752](https://github.com/microsoft/winget-pkgs/pull/509752). Once that pull
request is merged, install with:

```powershell
winget install movloat.sherpa
```

### Homebrew (macOS arm64 / Linux x86_64)
```bash
brew install movloat/tap/sherpa
```

### Shell script (Linux)
```bash
curl -fsSL https://raw.githubusercontent.com/movloat/sherpa/main/install.sh | sh
```

<details>
<summary>Manual binary download & PATH setup</summary>

Download the archive for your OS from the [releases page](https://github.com/movloat/sherpa/releases) and place the binary on your `PATH`. Use `sherpa-linux-x86_64` on Linux x86_64 and `sherpa-macos-arm64` on macOS arm64.

**Linux x86_64 (bash / zsh):**
```bash
mkdir -p ~/.local/bin
cp sherpa-linux-x86_64 ~/.local/bin/sherpa
chmod +x ~/.local/bin/sherpa
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
```

**macOS arm64 (zsh):**
```bash
mkdir -p ~/.local/bin
cp sherpa-macos-arm64 ~/.local/bin/sherpa
chmod +x ~/.local/bin/sherpa
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc
```

**PowerShell:**
```powershell
New-Item -ItemType Directory -Force "$HOME\bin" | Out-Null
Copy-Item .\sherpa-windows-x86_64.exe "$HOME\bin\sherpa.exe"
[Environment]::SetEnvironmentVariable("Path", [Environment]::GetEnvironmentVariable("Path", "User") + ";$HOME\bin", "User")
```
</details>

---

## Documentation

* **[Commands Reference](docs/COMMANDS.md)** — Full list of CLI commands, flags, and CI workflows.
* **[Configuration Reference](docs/CONFIG.md)** — Every `sherpa.toml` section, build profiles, tasks, hooks, and presets.
* **[Plugins & Extensions](docs/PLUGINS.md)** — Writing custom `sherpa-<name>` subcommands and reading `SHERPA_*` context.
* **[Contributing](CONTRIBUTING.md)** — Building Sherpa from source, architecture overview, and test gates.

## License

[MIT](LICENSE). Vendored Lute batteries are covered by their own MIT license ([vendor/LICENSE.lute](vendor/LICENSE.lute)).
