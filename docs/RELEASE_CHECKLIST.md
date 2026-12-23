# Release checklist

Gate for a public release. Every item was executed on 2026-12-23 against the working tree that was
pushed for v1.2.0 (JSON Schema and IDE wiring, typo suggestions and shell completions); commands are
listed so the check can be repeated.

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
| 2.2 | Relative markdown links resolve | ✅ checked against the v1.2.0 tree |
| 2.3 | README is a landing page with logo, install snippets and doc links | ✅ Rokit, WinGet (pending moderation), Homebrew, `install.sh`; schema/IDE and completions features; links to `docs/COMMANDS.md`, `docs/CONFIG.md`, `docs/PLUGINS.md`, `CONTRIBUTING.md` |
| 2.4 | CHANGELOG has a `v1.2.0` section with changes and release date | ✅ |
| 2.5 | Specification is current | ✅ `docs/AGENT_SPEC.md` section 16 covers the schema, suggestion and completion contracts |
| 2.6 | CLI output is in English | ✅ all user-facing strings in `src/` and `tests/` are English |
| 2.7 | Configuration and command references are complete | ✅ `docs/CONFIG.md` documents the schema directive, VS Code association and generated schema; `docs/COMMANDS.md` documents `schema` and `completions` |
| 2.8 | Release notes exist | ✅ [docs/release-notes/v1.2.0.md](release-notes/v1.2.0.md), published as the release body |
| 2.9 | Deferred signing preparation removed | ✅ signing docs, artifact configuration and workflow steps deleted; binaries remain unsigned |
| 2.10 | WinGet availability is documented accurately | ✅ README marks WinGet as pending moderation and links `microsoft/winget-pkgs#509752`; the PR carries the 1.2.0 manifests |
| 2.11 | Packaging dependency documentation is current | ✅ `packaging/README.md` documents `Rojo.Rokit >= 1.2.0`, `movloat/tap/rokit` and the current 1.2.0 manifests |

## 3. Build and quality

| # | Check | Command | Result |
| :--- | :--- | :--- | :--- |
| 3.1 | Type checking | `lute check src tests` | ✅ exit 0 |
| 3.2 | Linting | `lute lint src tests` | ✅ exit 0 |
| 3.3 | Formatting | `stylua --check src tests` | ✅ exit 0 |
| 3.4 | Unit tests | `lute run tests/run.luau` | ✅ 196/196 |
| 3.5 | Standalone binary builds | `lute compile src/main.luau --output build/sherpa.exe` | ✅ release Windows executable 8 585 344 B |
| 3.6 | Released binary smoke | `sherpa --version`, `sherpa help` | ✅ `sherpa 1.2.0`; PE metadata `ProductName=sherpa`, `ProductVersion=1.2.0` |
| 3.7 | Schema command and file | `sherpa schema`, `sherpa sync`, parse `.sherpa/sherpa.schema.json` | ✅ valid Draft-07 JSON covering all 12 sections and tool options |
| 3.8 | Fresh `init` writes schema wiring | `sherpa init ... --yes --preset=lute-app --editor=vscode --no-install` | ✅ `#:schema` directive, `.sherpa/sherpa.schema.json`, Even Better TOML association and extension recommendation |
| 3.9 | Settings merging and idempotency | edit `.vscode/settings.json`, run `sherpa sync` twice | ✅ user comment/settings/association preserved, second sync reports no changed files |
| 3.10 | Typo suggestions | `sherpa bld`, `sherpa task bld`, discovered `sherpa-deploy` | ✅ `Did you mean 'build'?`, task hint and plugin hint; no ANSI with `--no-color` / `NO_COLOR` |
| 3.11 | Completion scripts | `sherpa completions <shell>` | ✅ bash script passes `bash -n` and dynamic task/profile completion works in Git Bash; PowerShell script parses with 0 errors; unit tests cover all four shells and flags |
| 3.12 | Shell scripts parse | `sh -n install.sh packaging/homebrew/render.sh` | ✅ |
| 3.13 | WinGet manifest with Rokit dependency validates | `winget validate --manifest packaging/winget/manifests/m/movloat/sherpa/1.2.0` | ✅ passed; dependency `Rojo.Rokit [>= 1.2.0]` recognized |

## 4. CI/CD

| # | Check | Result |
| :--- | :--- | :--- |
| 4.1 | CI workflow for Windows + Ubuntu | ✅ `.github/workflows/ci.yml` |
| 4.2 | Release workflow builds Linux x86_64, Windows x86_64 and macOS arm64 binaries, generates `SHA256SUMS` and publishes assets | ✅ `.github/workflows/release.yml` |
| 4.3 | Release workflow publishes the tag's release notes file as the release body | ✅ `docs/release-notes/<tag>.md` |
| 4.4 | Homebrew publisher copies both formulas and renders the sherpa formula | ✅ v1.2.0 run updated `movloat/homebrew-tap` commit `0ac12d5` with `Formula/sherpa.rb` 1.2.0, macOS/Linux zip hashes and `Formula/rokit.rb` 1.2.0 |
| 4.5 | WinGet publisher is skipped without `WINGET_ENABLED` | ✅ job condition is gated by `vars.WINGET_ENABLED == 'true'`; variable and secret are unset while `microsoft/winget-pkgs#509752` is pending moderation |
| 4.6 | WinGet manifests declare the Rokit dependency | ✅ `Rojo.Rokit >= 1.2.0` in `Dependencies.PackageDependencies` |
| 4.7 | CI run on `main` is green | ✅ run [51338357506](https://github.com/movloat/sherpa/actions/runs/51338357506), commit `84712e4`: Ubuntu and Windows jobs green |
| 4.8 | Release workflow ran for the `v1.2.0` tag | ✅ run [51338356666](https://github.com/movloat/sherpa/actions/runs/51338356666) (`workflow_dispatch` with tag `v1.2.0`, macOS arm64 on `macos-15`): macOS/Linux/Windows builds, smoke tests, `publish release` and Homebrew update succeeded; WinGet job skipped as expected |
| 4.9 | Released artifacts are valid | ✅ Windows `sherpa-windows-x86_64.exe` (8 585 344 B, SHA-256 `f82f40d9…7ee8d541`) prints `sherpa 1.2.0` and carries PE metadata `ProductVersion=1.2.0`; Linux `sherpa-linux-x86_64` (10 439 792 B, SHA-256 `4a500206…2fb658`); macOS `sherpa-macos-arm64` (9 075 816 B, SHA-256 `945ad606…af1b2d`); all zip archives and `SHA256SUMS` are attached |

## 5. Release mechanics

| # | Check | Result |
| :--- | :--- | :--- |
| 5.1 | Version is `1.2.0` everywhere | ✅ `src/version.luau`, `CHANGELOG.md`, release notes |
| 5.2 | Git tag matches the release | ✅ annotated tag `v1.2.0` points at commit `1b8a896` |
| 5.3 | Repository metadata (description, topics) | ✅ carried over from v1.1.0 |
| 5.4 | Release notes | ✅ [docs/release-notes/v1.2.0.md](release-notes/v1.2.0.md), published as the release body |
| 5.5 | Release URL | ✅ <https://github.com/movloat/sherpa/releases/tag/v1.2.0> |

## 6. Known limitations (accepted for v1.2.0)

1. **Lute only publishes nightly tags** for the version used to build sherpa itself
   (`1.0.1-nightly.20261210` in the repository pin); generated projects use whatever release
   `rokit update` resolves.
2. **`@batteries/*` are vendored** because Lute 1.0.1 does not expose them at runtime.
3. **`fs.watch` is not recursive on Windows**, so the watcher subscribes per directory; a very deep
   tree costs more handles.
4. **No Windows code signing / notarisation yet.** Binaries are unsigned.
5. **WinGet is not connected yet.** The initial manifest pull request
   (<https://github.com/microsoft/winget-pkgs/pull/509752>) is pending moderation and currently
   carries the 1.2.0 manifests; the `WINGET_TOKEN` secret and `WINGET_ENABLED` variable are
   intentionally unset, so the `winget` job is skipped.
6. **Homebrew formula supports macOS arm64 and Linux x86_64 only**, and depends on a `rokit` formula
   hosted in `movloat/homebrew-tap` pinned to `1.2.0`.
7. **`sherpa check` depends on `luau-lsp` platform mode**; projects that mix Roblox and non-Roblox code
   in one tree are out of scope for v1.2.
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
14. **Dynamic completion names need a project.** The generated scripts complete tasks and build
    profiles by invoking `sherpa completions --candidates=...`; outside a valid `sherpa.toml` they
    fall back to the static command/flag completion.

## 7. Follow-ups after the release

* WinGet: once <https://github.com/microsoft/winget-pkgs/pull/509752> is merged, create the
  `WINGET_TOKEN` secret and set `WINGET_ENABLED=true` so future tags update `movloat.sherpa`.
* Release workflow: cache rokit tool downloads to speed up matrix builds.
* Roadmap tracks after v1.2.0: workspaces and the plugin registry.
* `sherpa logs`, Zed/Neovim editor integrations and incremental caching are minor releases, not
  roadmap gates.
* macOS Intel (x86_64) binary if there is demand; macOS arm64 is shipped from `macos-15`.
* Revisit `lune build` once Lune learns to bundle `require` in standalone builds.
