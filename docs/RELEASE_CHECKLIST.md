# Release checklist

Gate for a public release. Every item was executed on 2026-12-20 against the working tree that was
pushed for v1.0.0 (project metadata, plugins, documentation refresh and distribution packaging,
including macOS arm64); commands are listed so the check can be repeated.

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
| 2.2 | Relative markdown links resolve | ✅ checked against the v1.0.0 tree |
| 2.3 | README is a landing page with logo, install snippets and doc links | ✅ Rokit, WinGet (pending moderation), Homebrew, `install.sh`; links to `docs/COMMANDS.md`, `docs/CONFIG.md`, `docs/PLUGINS.md`, `CONTRIBUTING.md` |
| 2.4 | CHANGELOG has a `v1.0.0` section with changes and release date | ✅ |
| 2.5 | Specification is current | ✅ `docs/AGENT_SPEC.md` section 14 covers v1.0.0 metadata, plugins, Windows metadata and distribution |
| 2.6 | CLI output is in English | ✅ all user-facing strings in `src/` and `tests/` are English |
| 2.7 | Configuration and command references are complete | ✅ `docs/CONFIG.md` and `docs/COMMANDS.md`; `docs/PLUGINS.md` documents `SHERPA_*` and `sherpa metadata` |
| 2.8 | Release notes exist | ✅ [docs/release-notes/v1.0.0.md](release-notes/v1.0.0.md), published as the release body |
| 2.9 | Deferred signing preparation removed | ✅ signing docs, artifact configuration and workflow steps deleted; binaries remain unsigned |
| 2.10 | WinGet availability is documented accurately | ✅ README marks WinGet as pending moderation and links `microsoft/winget-pkgs#509752` |

## 3. Build and quality

| # | Check | Command | Result |
| :--- | :--- | :--- | :--- |
| 3.1 | Type checking | `lute check src tests` | ✅ exit 0 |
| 3.2 | Linting | `lute lint src tests` | ✅ exit 0 |
| 3.3 | Formatting | `stylua --check src tests` | ✅ exit 0 |
| 3.4 | Unit tests | `lute run tests/run.luau` | ✅ 162/162 |
| 3.5 | Standalone binary builds | `lute compile src/main.luau --output build/sherpa.exe` | ✅ 8 563 982 B on Windows |
| 3.6 | Released binary smoke | `sherpa --version`, `sherpa help` | ✅ `sherpa 1.0.0`; help prints the command overview |
| 3.7 | Metadata and plugin context | `sherpa metadata --format-version=1`, config/metadata tests | ✅ deterministic JSON, resolved profiles, raw `[plugins.<name>]`, `SHERPA_*` env covered by tests |
| 3.8 | Templates are embedded | smoke test runs outside the repository, so no `src/templates/` is reachable | ✅ |
| 3.9 | Shell scripts parse | `sh -n install.sh packaging/homebrew/render.sh` | ✅ |
| 3.10 | Rokit-compatible zip assets | `sherpa-windows-x86_64.zip` (`sherpa.exe`), `sherpa-linux-x86_64.zip` (`sherpa`, executable bit), `sherpa-macos-arm64.zip` (`sherpa`) | ✅ workflow packages all three archives next to the raw binaries |
| 3.11 | Generated templates remain Lune-compatible | `lune-app` `test` and `build` | ✅ Lune 0.10.5 does not parse `const`; templates keep `local` |

## 4. CI/CD

| # | Check | Result |
| :--- | :--- | :--- |
| 4.1 | CI workflow for Windows + Ubuntu | ✅ `.github/workflows/ci.yml` |
| 4.2 | Release workflow builds Linux x86_64, Windows x86_64 and macOS arm64 binaries, generates `SHA256SUMS` and publishes assets | ✅ `.github/workflows/release.yml` |
| 4.3 | Release workflow publishes the tag's release notes file as the release body | ✅ `docs/release-notes/<tag>.md` |
| 4.4 | WinGet publisher is skipped without `WINGET_ENABLED` | ✅ job condition is gated by `vars.WINGET_ENABLED == 'true'`; variable and secret are unset while `microsoft/winget-pkgs#509752` is pending moderation |
| 4.5 | Homebrew publisher is gated by `HOMEBREW_TAP_ENABLED` | ✅ repository variable `HOMEBREW_TAP_ENABLED=true` and `HOMEBREW_TAP_TOKEN` secret are configured; the v1.0.0 run updated `movloat/homebrew-tap` `Formula/sherpa.rb` to `1.0.0` with macOS arm64 and Linux x86_64 entries |
| 4.6 | CI run on `main` is green | ✅ run [50569939072](https://github.com/movloat/sherpa/actions/runs/50569939072), commit `5288085`: Ubuntu and Windows jobs green |
| 4.7 | Release workflow ran for the `v1.0.0` tag | ✅ initial tag run [50569943366](https://github.com/movloat/sherpa/actions/runs/50569943366): linux + windows builds, smoke tests, `publish release` and Homebrew update succeeded; extended run [50571254697](https://github.com/movloat/sherpa/actions/runs/50571254697): rebuilt all three platforms, macOS arm64 build passed smoke tests, assets were republished and the Homebrew formula updated with both platform hashes; the WinGet job was skipped as expected |
| 4.8 | Released artifacts are valid | ✅ Windows `sherpa-windows-x86_64.exe` (8 565 006 B, SHA-256 `e16d5de4…3b834719`) prints `sherpa 1.0.0` and carries PE metadata `ProductName=sherpa`, `ProductVersion=1.0.0`; Linux `sherpa-linux-x86_64` (10 419 454 B, SHA-256 `ff7c1c01…28f311e8`) passed the workflow smoke test; macOS `sherpa-macos-arm64` (9 055 478 B, SHA-256 `ae5b6ca6…01504c1e`) is a Mach-O arm64 executable and passed the workflow smoke test; all three zip archives and `SHA256SUMS` are attached |
| 4.9 | macOS arm64 runner availability | ✅ `macos-latest` (arm64) built successfully; GitHub notes that macOS arm64 jobs may queue longer during high demand, but this is no longer a blocker |

## 5. Release mechanics

| # | Check | Result |
| :--- | :--- | :--- |
| 5.1 | Version is `1.0.0` everywhere | ✅ `src/version.luau`, `CHANGELOG.md`, release notes |
| 5.2 | Git tag matches the release | ✅ annotated tag `v1.0.0` points at commit `5288085` |
| 5.3 | Repository metadata (description, topics) | ✅ carried over from v0.1.4 |
| 5.4 | Release notes | ✅ [docs/release-notes/v1.0.0.md](release-notes/v1.0.0.md), published as the release body |
| 5.5 | Release URL | ✅ <https://github.com/movloat/sherpa/releases/tag/v1.0.0> |

## 6. Known limitations (accepted for v1.0.0)

1. **Lute only publishes nightly tags** (`1.0.1-nightly.20261210` in the pins) and `process.onSignal`
   lives on that line. Move to stable once `luau-lang/lute` tags a release and re-run the matrix.
2. **`@batteries/*` are vendored** because Lute 1.0.1 does not expose them at runtime.
3. **`fs.watch` is not recursive on Windows**, so the watcher subscribes per directory; a very deep
   tree costs more handles.
4. **No Windows code signing / notarisation yet.** Binaries are unsigned.
5. **WinGet is not connected yet.** The initial manifest pull request
   (<https://github.com/microsoft/winget-pkgs/pull/509752>) is pending moderation; the `WINGET_TOKEN`
   secret and `WINGET_ENABLED` variable are intentionally unset, so the `winget` job is skipped.
6. **Homebrew formula supports macOS arm64 and Linux x86_64 only**; other platforms build from
   source.
7. **`sherpa check` depends on `luau-lsp` platform mode**; projects that mix Roblox and non-Roblox code
   in one tree are out of scope for v1.0.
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
    `[tools.rocale]` with a universe/place ID and a `ROBLOX_API_KEY` (or `--apiKey`); it is not a
    local runner.

## 7. Follow-ups after the release

* WinGet: once <https://github.com/microsoft/winget-pkgs/pull/509752> is merged, create the
  `WINGET_TOKEN` secret and set `WINGET_ENABLED=true` so future tags update `movloat.sherpa`.
* Release workflow: cache rokit tool downloads to speed up matrix builds.
* Roadmap tracks after v1.0.0: workspaces and the plugin registry.
* `sherpa logs`, Zed/Neovim editor integrations and incremental caching are minor releases, not
  roadmap gates.
* macOS Intel (x86_64) binary if there is demand; macOS arm64 is shipped from `macos-latest`.
* Revisit `lune build` once Lune learns to bundle `require` in standalone builds.
