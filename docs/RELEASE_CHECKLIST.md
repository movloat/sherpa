# Release checklist

Gate for a public release. Every item was executed on 2026-12-20 against the working tree that was
pushed for v1.1.0 (declarative tools/packages, pkg/tool commands, `rocale` defaults, latest tool
resolution on `init`, packaging dependencies and a refreshed Homebrew formula); commands are listed
so the check can be repeated.

## 1. Repository hygiene

| # | Check | Command | Result |
| :--- | :--- | :--- | :--- |
| 1.1 | Toolchain configs are tracked | `git ls-files rokit.toml .luaurc stylua.toml .styluaignore` | ✅ all present |
| 1.2 | Local-only files are ignored | `git ls-files .env .vscode .agents` | ✅ nothing tracked (`.env`, `.vscode/`, `.agents/` are in `.gitignore`) |
| 1.3 | No build artifacts or binaries tracked | `git ls-files \| grep -E '(^|/)(build\|\.sherpa\|dist)/\|\.exe$\|sourcemap\.json$'` | ✅ none |
| 1.4 | No secret-like strings in tracked files | scan for `API_KEY`, `gho_`, `ghp_`, `sk-`, `PRIVATE KEY` | ✅ none |
| 1.5 | License present | `ls LICENSE vendor/LICENSE.lute` | ✅ MIT for the project, MIT for vendored Lute code |
| 1.6 | Vendored code attributed | `vendor/NOTICE.md` with source, license and re-sync instructions | ✅ |

## 2. Documentation

| # | Check | Result |
| :--- | :--- | :--- |
| 2.1 | Docs are in English | ✅ `README.md`, `CHANGELOG.md`, `AGENTS.md`, `CONTRIBUTING.md`, `docs/*.md` |
| 2.2 | Relative markdown links resolve | ✅ checked against the v1.1.0 tree |
| 2.3 | README is a landing page with logo, install snippets and doc links | ✅ Rokit, WinGet (pending moderation), Homebrew, `install.sh`; links to `docs/COMMANDS.md`, `docs/CONFIG.md`, `docs/PLUGINS.md`, `CONTRIBUTING.md` |
| 2.4 | CHANGELOG has a `v1.1.0` section with changes and release date | ✅ |
| 2.5 | Specification is current | ✅ `docs/AGENT_SPEC.md` section 15 covers `rocale` defaults, declarative sections, pkg/tool commands, init resolution and packaging dependencies |
| 2.6 | CLI output is in English | ✅ all user-facing strings in `src/` and `tests/` are English |
| 2.7 | Configuration and command references are complete | ✅ `docs/CONFIG.md` covers `[tools]`, `[packages]`, `[tool_options.*]`; `docs/COMMANDS.md` covers pkg/tool commands |
| 2.8 | Release notes exist | ✅ [docs/release-notes/v1.1.0.md](release-notes/v1.1.0.md), published as the release body |
| 2.9 | Deferred signing preparation removed | ✅ signing docs, artifact configuration and workflow steps deleted; binaries remain unsigned |
| 2.10 | WinGet availability is documented accurately | ✅ README marks WinGet as pending moderation and links `microsoft/winget-pkgs#509752` |
| 2.11 | Packaging dependency documentation is current | ✅ `packaging/README.md` documents `Rojo.Rokit >= 1.2.0` and `movloat/tap/rokit` |

## 3. Build and quality

| # | Check | Command | Result |
| :--- | :--- | :--- | :--- |
| 3.1 | Type checking | `lute check src tests` | ✅ exit 0 |
| 3.2 | Linting | `lute lint src tests` | ✅ exit 0 |
| 3.3 | Formatting | `stylua --check src tests` | ✅ exit 0 |
| 3.4 | Unit tests | `lute run tests/run.luau` | ✅ 182/182 |
| 3.5 | Standalone binary builds | `lute compile src/main.luau --output build/sherpa.exe` | ✅ 8 571 947 B on Windows |
| 3.6 | Released binary smoke | `sherpa --version`, `sherpa help` | ✅ `sherpa 1.1.0`; PE metadata `ProductName=sherpa`, `ProductVersion=1.1.0` |
| 3.7 | `init` resolves latest versions | `sherpa init --yes --preset=lute-app`, then inspect `[tools]`/`rokit.toml` | ✅ one `rokit update` resolves latest versions and writes them into `[tools]` |
| 3.8 | Declarative manifests are idempotent | edit `[packages]`, run `sherpa sync` twice | ✅ `pesde.toml` is updated and stays stable |
| 3.9 | Package/tool commands work | `install pkg`, `update pkg`, `remove pkg`, `install tool`, `remove tool` | ✅ verified in temporary projects |
| 3.10 | Roblox presets default to `rocale` | `init --preset=roblox-game|plugin|package --yes --no-install` | ✅ `runner = "rocale"`, `[tool_options.rocale]`, `rocale-cli` pinned |
| 3.11 | Shell scripts parse | `sh -n install.sh packaging/homebrew/render.sh` | ✅ |
| 3.12 | WinGet manifest with Rokit dependency validates | `winget validate --manifest packaging/winget/manifests/m/movloat/sherpa/1.1.0` | ✅ passed; dependency `Rojo.Rokit [>= 1.2.0]` recognized |

## 4. CI/CD

| # | Check | Result |
| :--- | :--- | :--- |
| 4.1 | CI workflow for Windows + Ubuntu | ✅ `.github/workflows/ci.yml` |
| 4.2 | Release workflow builds Linux x86_64, Windows x86_64 and macOS arm64 binaries, generates `SHA256SUMS` and publishes assets | ✅ `.github/workflows/release.yml` |
| 4.3 | Release workflow publishes the tag's release notes file as the release body | ✅ `docs/release-notes/<tag>.md` |
| 4.4 | Homebrew publisher copies both formulas and renders the sherpa formula | ✅ v1.1.0 run updated `movloat/homebrew-tap` `Formula/sherpa.rb` (`depends_on "movloat/tap/rokit"`) and `Formula/rokit.rb` (Rokit `1.2.0`) |
| 4.5 | WinGet publisher is skipped without `WINGET_ENABLED` | ✅ job condition is gated by `vars.WINGET_ENABLED == 'true'`; variable and secret are unset while `microsoft/winget-pkgs#509752` is pending moderation |
| 4.6 | WinGet manifests declare the Rokit dependency | ✅ `Rojo.Rokit >= 1.2.0` in `Dependencies.PackageDependencies` |
| 4.7 | CI run on `main` is green | ✅ run [50583906911](https://github.com/movloat/sherpa/actions/runs/50583906911), commit `82d972a`: Ubuntu and Windows jobs green |
| 4.8 | Release workflow ran for the `v1.1.0` tag | ✅ run [50583910156](https://github.com/movloat/sherpa/actions/runs/50583910156): macOS/Linux/Windows builds, smoke tests, `publish release` and Homebrew update succeeded; WinGet job skipped as expected |
| 4.9 | Released artifacts are valid | ✅ Windows `sherpa-windows-x86_64.exe` (8 572 971 B, SHA-256 `e4857ca3…bc9bdbd7`) prints `sherpa 1.1.0` and carries PE metadata `ProductVersion=1.1.0`; Linux `sherpa-linux-x86_64` (10 427 419 B, SHA-256 `6b7ec8a3…674d531a`); macOS `sherpa-macos-arm64` (9 063 443 B, SHA-256 `dd3fbe1d…be649e3d`); all zip archives and `SHA256SUMS` are attached |

## 5. Release mechanics

| # | Check | Result |
| :--- | :--- | :--- |
| 5.1 | Version is `1.1.0` everywhere | ✅ `src/version.luau`, `CHANGELOG.md`, release notes |
| 5.2 | Git tag matches the release | ✅ annotated tag `v1.1.0` points at commit `82d972a` |
| 5.3 | Repository metadata (description, topics) | ✅ carried over from v1.0.0 |
| 5.4 | Release notes | ✅ [docs/release-notes/v1.1.0.md](release-notes/v1.1.0.md), published as the release body |
| 5.5 | Release URL | ✅ <https://github.com/movloat/sherpa/releases/tag/v1.1.0> |

## 6. Known limitations (accepted for v1.1.0)

1. **Lute only publishes nightly tags** for the version used to build sherpa itself
   (`1.0.1-nightly.20261210` in the repository pin); generated projects use whatever release
   `rokit update` resolves.
2. **`@batteries/*` are vendored** because Lute 1.0.1 does not expose them at runtime.
3. **`fs.watch` is not recursive on Windows**, so the watcher subscribes per directory; a very deep
   tree costs more handles.
4. **No Windows code signing / notarisation yet.** Binaries are unsigned.
5. **WinGet is not connected yet.** The initial manifest pull request
   (<https://github.com/microsoft/winget-pkgs/pull/509752>) is pending moderation; the `WINGET_TOKEN`
   secret and `WINGET_ENABLED` variable are intentionally unset, so the `winget` job is skipped.
6. **Homebrew formula supports macOS arm64 and Linux x86_64 only**, and depends on a `rokit` formula
   hosted in `movloat/homebrew-tap` pinned to `1.2.0`.
7. **`sherpa check` depends on `luau-lsp` platform mode**; projects that mix Roblox and non-Roblox code
   in one tree are out of scope for v1.1.
8. **macOS Intel (x86_64) binary is not shipped.** Only macOS arm64 is published; build from source
   on Intel macOS with `lute compile src/main.luau --output build/sherpa`.
9. **`lune build` cannot bundle `require`** (Lune 0.10.5): the standalone binary only works for a
   single-file entrypoint, and `sherpa build` warns about it instead of hiding the limitation.
10. **`sherpa dev` on Lune/Lute reruns the entrypoint synchronously**, so a long-running entrypoint
    blocks the watcher — `sherpa run` exists for those.
11. **`pesde` is not pinned in `rokit.toml`**: rokit asks for trust per tool on install, so sherpa keeps
    the package manager a `PATH` tool (install it once with `rokit add pesde-pkg/pesde`).
12. **`[tasks]` are shell command lines.** They run through `cmd /c` / `sh -c`, and forwarded
    arguments are quoted only when they contain characters outside a conservative safe set — the same
    contract as `npm run` / `cargo` wrappers. A task that calls `sherpa build` is not detected as
    recursion.
13. **`rocale` tests need Roblox Open Cloud**: `[test].runner = "rocale"` is Roblox-only, requires
    `[tool_options.rocale]` with a universe/place ID and a `ROBLOX_API_KEY` (or `--apiKey`); it is not a
    local runner.

## 7. Follow-ups after the release

* WinGet: once <https://github.com/microsoft/winget-pkgs/pull/509752> is merged, create the
  `WINGET_TOKEN` secret and set `WINGET_ENABLED=true` so future tags update `movloat.sherpa`.
* Submit the v1.1.0 WinGet manifests (including `Rojo.Rokit >= 1.2.0`) after the initial package is
  accepted.
* Release workflow: cache rokit tool downloads to speed up matrix builds.
* Roadmap tracks after v1.1.0: workspaces and the plugin registry.
* `sherpa logs`, Zed/Neovim editor integrations and incremental caching are minor releases, not
  roadmap gates.
* macOS Intel (x86_64) binary if there is demand; macOS arm64 is shipped from `macos-latest`.
* Revisit `lune build` once Lune learns to bundle `require` in standalone builds.
