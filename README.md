<div align="center">
  <img src="docs/img/logo.svg" alt="Sherpa Logo" width="120">
  <h1>Sherpa</h1>
  <p><strong>Luau CLI orchestrator and toolchain manager</strong></p>


  <p>
    <img src="https://img.shields.io/badge/language-Luau-2563EB?style=flat-square&logo=luau&logoColor=white" alt="Luau">
    <img src="https://img.shields.io/badge/runtimes-Roblox%20%7C%20Lune%20%7C%20Lute-1e293b?style=flat-square" alt="Runtimes">
    <img src="https://img.shields.io/github/v/release/movloat/sherpa?style=flat-square&color=2e65b0" alt="Version">
    <img src="https://img.shields.io/github/license/movloat/sherpa?style=flat-square&color=2e65b0" alt="License">
  </p>
</div>

*Think of it like **Vite** or **Cargo**, but for the **Luau** ecosystem.*

<hr>

▸ [Installation](#installation)<br>
▸ [Quick start](#quick-start)<br>
▸ [Concept and roadmap](docs/CONCEPT.md)<br>
▸ [Commands](docs/COMMANDS.md)<br>
▸ [Configuration](docs/CONFIG.md)<br>
▸ [Contributing](CONTRIBUTING.md)<br>
▸ [Code signing policy](docs/CODE_SIGNING_POLICY.md)

<hr>

## Installation

### Recommended: Rokit

Install sherpa globally through [Rokit](https://github.com/rojo-rbx/rokit):

```bash
rokit add --global movloat/sherpa
```

Or pin it in a project's `rokit.toml`:

```toml
[tools]
sherpa = "movloat/sherpa@0.1.4"
```

and run `rokit install`. Rokit may ask you to trust `movloat/sherpa` on first install.

Windows binaries are currently unsigned; SignPath signing is deferred. See the
[code signing policy](docs/CODE_SIGNING_POLICY.md).

### Linux install script

```bash
curl -fsSL https://raw.githubusercontent.com/movloat/sherpa/main/install.sh | sh
```

The script installs `sherpa` into `$HOME/.local/bin` by default and verifies `SHA256SUMS` when the
release publishes one. Use `--version <version>` or `--dir <directory>` to override the release or
installation directory. See [install.sh](install.sh) for the script itself.

WinGet (`movloat.sherpa`) and Homebrew tap packages are being prepared but are not published yet; the
manifests and update workflows are documented in [packaging/README.md](packaging/README.md).

### Manual download

Download the binary for your platform from the
[releases page](https://github.com/movloat/sherpa/releases) and put it on your `PATH`.

### bash / zsh

```bash
mkdir -p ~/.local/bin
cp sherpa-linux-x86_64 ~/.local/bin/sherpa
chmod +x ~/.local/bin/sherpa
export PATH="$HOME/.local/bin:$PATH"
# persist it
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc   # or ~/.zshrc
```

### PowerShell

```powershell
New-Item -ItemType Directory -Force "$HOME\bin" | Out-Null
Copy-Item .\sherpa-windows-x86_64.exe "$HOME\bin\sherpa.exe"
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
sherpa init                     # preset wizard
sherpa init demo --preset=lute-app
sherpa init . --yes --preset=roblox-game --editor=none

cd demo
sherpa dev                      # roblox: rojo serve + watcher; lune/lute: rerun on change
sherpa run -- --flag            # lune/lute only
sherpa build                    # with the profile's output
sherpa check                    # stylua + luau-lsp (+ lute check/lint on Lute)
sherpa test                     # runner from [test]
sherpa ci                       # pesde install -> sync -> check -> test -> build
sherpa doctor --fix             # inspect and repair the environment
```

## Building from source

Requires [rokit](https://github.com/rojo-rbx/rokit); the toolchain is pinned in
[rokit.toml](rokit.toml):

```bash
rokit install
lute setup
lute check src tests
lute lint src tests
stylua --check src tests
lute run tests/run.luau
lute compile src/main.luau --output build/sherpa
```

## Vendored code

`vendor/batteries/` is a snapshot of the `batteries` library from the Lute repository (MIT).
Details and re-sync instructions: [vendor/NOTICE.md](vendor/NOTICE.md).

## License

[MIT](LICENSE). Vendored Lute code is covered by its own MIT license —
see [vendor/LICENSE.lute](vendor/LICENSE.lute).
