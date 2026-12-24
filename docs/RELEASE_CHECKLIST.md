# Release checklist

Gate for a public release. Every item was executed on 2026-12-25 against the v1.3.1 patch release
(shell detection through Rokit shims and Store `pwsh`); commands are listed so the check can be
repeated.

## 1. Repository hygiene

| # | Check | Command | Result |
| :--- | :--- | :--- | :--- |
| 1.1 | Toolchain configs are tracked | `git ls-files rokit.toml .luaurc stylua.toml .styluaignore` | ✅ all present |
| 1.2 | Local-only files are ignored | `git ls-files .env .vscode .sherpa .agents` | ✅ nothing tracked |
| 1.3 | No build artifacts or binaries tracked | `git ls-files \| grep -E '(^|/)(build\|\.sherpa\|dist)/\|\.exe$\|sourcemap\.json$'` | ✅ none |
| 1.4 | No secret-like strings in tracked files | scan for credential patterns; env-var references only | ✅ no committed credentials; `ROBLOX_API_KEY` is only referenced as an environment variable |
| 1.5 | License present | `ls LICENSE vendor/LICENSE.lute` | ✅ MIT for the project, MIT for vendored Lute code |
| 1.6 | Vendored code attributed | `vendor/NOTICE.md` with source, license and re-sync instructions | ✅ |

## 2. Documentation

| # | Check | Result |
| :--- | :--- | :--- |
| 2.1 | Docs are in English | ✅ `README.md`, `CHANGELOG.md`, `AGENTS.md`, `CONTRIBUTING.md`, `docs/*.md` |
| 2.2 | Relative markdown links resolve | ✅ 19 markdown files checked against the v1.3.1 tree |
| 2.3 | README is a landing page with logo, install snippets and doc links | ✅ Rokit, WinGet (pending moderation), Homebrew, `install.sh`; schema/IDE, completions, editor hiding and automatic completion install; links to `docs/COMMANDS.md`, `docs/CONFIG.md`, `docs/PLUGINS.md`, `CONTRIBUTING.md` |
| 2.4 | CHANGELOG has a `v1.3.1` section with changes and release date | ✅ |
| 2.5 | Specification is current | ✅ `docs/AGENT_SPEC.md` section 17.2 documents ancestor walking, shim skipping and App Execution Alias resolution |
| 2.6 | CLI output is in English | ✅ all user-facing strings in `src/` and `tests/` are English |
| 2.7 | Configuration and command references are complete | ✅ `docs/COMMANDS.md` describes detection through launchers and its profile paths |
| 2.8 | Release notes exist | ✅ [docs/release-notes/v1.3.1.md](release-notes/v1.3.1.md), published as the release body |
| 2.9 | Deferred signing preparation removed | ✅ signing docs, artifact configuration and workflow steps deleted; binaries remain unsigned |
| 2.10 | WinGet availability is documented accurately | ✅ README marks WinGet as pending moderation and links `microsoft/winget-pkgs#509752`; the PR carries the 1.3.1 manifests |
| 2.11 | Packaging dependency documentation is current | ✅ `packaging/README.md` documents `Rojo.Rokit >= 1.2.0`, `movloat/tap/rokit` and the current 1.3.1 manifests |

## 3. Build and quality

| # | Check | Command | Result |
| :--- | :--- | :--- | :--- |
| 3.1 | Type checking | `lute check src tests` | ✅ exit 0 |
| 3.2 | Linting | `lute lint src tests` | ✅ exit 0 |
| 3.3 | Formatting | `stylua --check src tests` | ✅ exit 0 |
| 3.4 | Unit tests | `lute run tests/run.luau` | ✅ 206/206 |
| 3.5 | Standalone binary builds | `lute compile src/main.luau --output build/sherpa.exe` | ✅ `sherpa 1.3.1` |
| 3.6 | Released binary smoke | `sherpa --version`, `sherpa --help` | ✅ `sherpa 1.3.1`; PE metadata `ProductName=sherpa`, `ProductVersion=1.3.1`; zip member matches the standalone executable |
| 3.7 | Shell detection fix reproduced | Windows Terminal with the installed Rokit shim | ✅ before the fix the immediate parent was the generic `sherpa.exe` shim and detection reported no shell |
| 3.8 | Released fix through the real shim | 1.3.1 executable temporarily swapped into `tool-storage`, global shim used, temporary home | ✅ PowerShell detected, completions written to `Documents\PowerShell\Microsoft.PowerShell_profile.ps1`; original 1.3.0 binary restored and its SHA-256 verified |
| 3.9 | Manual terminal verification | Windows Terminal and VS Codium integrated terminal | ✅ maintainer verified the fix in both terminals before authorizing the release |
| 3.10 | Shell scripts parse | `sh -n install.sh packaging/homebrew/render.sh` | ✅ |
| 3.11 | WinGet manifest with Rokit dependency validates | `winget validate --manifest packaging/winget/manifests/m/movloat/sherpa/1.3.1` | ✅ passed; warning for unverified dependency `Rojo.Rokit [>= 1.2.0]` |

## 4. CI/CD

| # | Check | Result |
| :--- | :--- | :--- |
| 4.1 | CI workflow for Windows + Ubuntu | ✅ `.github/workflows/ci.yml` |
| 4.2 | Release workflow builds Linux x86_64, Windows x86_64 and macOS arm64 binaries, generates `SHA256SUMS` and publishes assets | ✅ `.github/workflows/release.yml` |
| 4.3 | Release workflow publishes the tag's release notes file as the release body | ✅ `docs/release-notes/<tag>.md` |
| 4.4 | Homebrew publisher copies both formulas and renders the sherpa formula | ✅ v1.3.1 run updated `movloat/homebrew-tap` commit `071787e` with `Formula/sherpa.rb` 1.3.1, macOS/Linux zip hashes and `Formula/rokit.rb` 1.2.0 |
| 4.5 | WinGet publisher is skipped without `WINGET_ENABLED` | ✅ job condition is gated by `vars.WINGET_ENABLED == 'true'`; variable and secret are unset while `microsoft/winget-pkgs#509752` is pending moderation |
| 4.6 | WinGet manifests declare the Rokit dependency | ✅ `Rojo.Rokit >= 1.2.0` in `Dependencies.PackageDependencies` |
| 4.7 | CI run on `main` is green | ✅ run [51667210458](https://github.com/movloat/sherpa/actions/runs/51667210458), commit `49af052`: Ubuntu and Windows jobs green |
| 4.8 | Release workflow ran for the `v1.3.1` tag | ✅ first tag-push run [51667215654](https://github.com/movloat/sherpa/actions/runs/51667215654) failed because GitHub cancelled the macOS job after 15 minutes in the hosted-runner queue; retry [51669836114](https://github.com/movloat/sherpa/actions/runs/51669836114) (`workflow_dispatch` with tag `v1.3.1`) succeeded: all three builds, smoke tests, `publish release` and Homebrew update succeeded; WinGet job skipped as expected |
| 4.9 | Released artifacts are valid | ✅ Windows `sherpa-windows-x86_64.exe` (8 590 779 B, SHA-256 `33faa63c…37e6896`) prints `sherpa 1.3.1`, carries PE metadata `ProductVersion=1.3.1`, and matches the zip member; Linux `sherpa-linux-x86_64` (10 445 227 B, SHA-256 `1b12dc3e…72f379af2`); macOS `sherpa-macos-arm64` (9 081 251 B, SHA-256 `171adeff…408c874`); all zip archives and `SHA256SUMS` are attached and every published checksum matches |
| 4.10 | WinGet pull request carries the current release | 🔄 [microsoft/winget-pkgs#509752](https://github.com/microsoft/winget-pkgs/pull/509752) updated to 1.3.1 (head `22c4a21`); `01. Pull Request Validation` and `02. Manifest Validation` pass, remaining checks running at record time |

## 5. Release mechanics

| # | Check | Result |
| :--- | :--- | :--- |
| 5.1 | Version is `1.3.1` everywhere | ✅ `src/version.luau`, `CHANGELOG.md`, release notes, `install.sh` example, release workflow default |
| 5.2 | Git tag matches the release | ✅ annotated tag `v1.3.1` points at commit `49af052` |
| 5.3 | Repository metadata (description, topics) | ✅ carried over from v1.3.0 |
| 5.4 | Release notes | ✅ [docs/release-notes/v1.3.1.md](release-notes/v1.3.1.md), published as the release body |
| 5.5 | Release URL | ✅ <https://github.com/movloat/sherpa/releases/tag/v1.3.1> |

## 6. Known limitations (accepted for v1.3.1)

1. **Automatic completion installation supports bash, zsh, fish and PowerShell only.** Unsupported
   shells (`cmd`, `sh`, `dash`, ...) are skipped and keep the manual `sherpa completions <shell>` path.
2. **`sherpa init --yes` does not install completions**, by design, because it must not edit a shell
   profile in a non-interactive run.
3. **PowerShell 7 must be discoverable through PATH or a Windows App Execution Alias** for profile
   selection. An unpacked `pwsh` launched outside PATH falls back to the Windows PowerShell profile
   location.
4. **VS Code exclusions are presentation settings.** `files.exclude` hides `.vscode` and `.sherpa`
   from the Explorer/search, but does not change the filesystem; `editor.nesting = false` leaves both
   folders visible.
5. **The first `sherpa sync` after `init` can compact the nested JSON objects in
   `.vscode/settings.json` once**; subsequent runs are stable.
6. **Lute only publishes nightly tags** for the version used to build sherpa itself
   (`1.0.1-nightly.20261210` in the repository pin); generated projects use whatever release
   `rokit update` resolves.
7. **`@batteries/*` are vendored** because Lute 1.0.1 does not expose them at runtime.
8. **`fs.watch` is not recursive on Windows**, so the watcher subscribes per directory; a very deep
   tree costs more handles.
9. **No Windows code signing / notarisation yet.** Binaries are unsigned.
10. **WinGet is not connected yet.** The initial manifest pull request
    (<https://github.com/microsoft/winget-pkgs/pull/509752>) is pending moderation and currently
    carries the 1.3.1 manifests; the `WINGET_TOKEN` secret and `WINGET_ENABLED` variable are
    intentionally unset, so the `winget` job is skipped.
11. **Homebrew formula supports macOS arm64 and Linux x86_64 only**, and depends on a `rokit` formula
    hosted in `movloat/homebrew-tap` pinned to `1.2.0`.
12. **`sherpa check` depends on `luau-lsp` platform mode**; projects that mix Roblox and non-Roblox
    code in one tree remain out of scope.
13. **macOS Intel (x86_64) binary is not shipped.** Only macOS arm64 is published.
14. **`lune build` cannot bundle `require`** (Lune 0.10.5): the standalone binary only works for a
    single-file entrypoint, and `sherpa build` warns about it.
15. **`sherpa dev` on Lune/Lute reruns the entrypoint synchronously**, so a long-running entrypoint
    blocks the watcher — `sherpa run` exists for those.
16. **`pesde` is not pinned in `rokit.toml`**: rokit asks for trust per tool on install, so sherpa
    keeps the package manager a `PATH` tool.
17. **`[tasks]` are shell command lines.** They run through `cmd /c` / `sh -c`, and forwarded
    arguments are quoted only when they contain characters outside a conservative safe set.
18. **`rocale` tests need Roblox Open Cloud**: `[test].runner = "rocale"` is Roblox-only, requires
    `[tool_options.rocale]` with a universe/place ID and a `ROBLOX_API_KEY` (or `--apiKey`).
19. **Dynamic completion names need a project.** Outside a valid `sherpa.toml` the generated scripts
    fall back to static command/flag completion.

## 7. Follow-ups after the release

* WinGet: once <https://github.com/microsoft/winget-pkgs/pull/509752> is merged, create the
  `WINGET_TOKEN` secret and set `WINGET_ENABLED=true` so future tags update `movloat.sherpa`.
* Release workflow: cache rokit tool downloads; retry a release if GitHub cancels the queued macOS
  job after its 15-minute wait.
* Roadmap tracks after v1.3.x: workspaces and the plugin registry.
* Make `.vscode/settings.json` formatting stable between the first write and later JSONC patches.
* Resolve PowerShell profiles from the detected shell's executable path so a portable `pwsh` outside
  PATH needs no fallback to the default Documents location.
* Shell installers for other shells remain manual via `sherpa completions <shell>`.
