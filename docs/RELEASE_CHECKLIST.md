# Release checklist

Gate for a public release. Every item was executed on 2026-12-16 against the working tree that was
pushed for v0.1.4 (modern Luau, split docs, rocale configuration, preset/toolchain audit); commands
are listed so the check can be repeated.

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
| 2.1 | Docs are in English | ✅ `README.md`, `CHANGELOG.md`, `AGENTS.md`, `docs/*.md` |
| 2.2 | Relative markdown links resolve | ✅ checked during the v0.1.4 docs split |
| 2.3 | README is a concise landing page with logo, install snippets and doc links | ✅ `docs/CONFIG.md`, `docs/COMMANDS.md`, `docs/CONCEPT.md` |
| 2.4 | CHANGELOG has a `v0.1.4` section with changes and release date | ✅ |
| 2.5 | Specification is current | ✅ `docs/AGENT_SPEC.md` has a v0.1.4 section |
| 2.6 | CLI output is in English | ✅ all user-facing strings in `src/` and `tests/` are English |
| 2.7 | Configuration and command references are complete | ✅ `docs/CONFIG.md` (all sections, presets, generated files, tool pins) and `docs/COMMANDS.md` (all commands and tool order) |
| 2.8 | Release notes exist | ✅ [docs/release-notes/v0.1.4.md](release-notes/v0.1.4.md), published as the release body |

## 3. Build and quality

| # | Check | Command | Result |
| :--- | :--- | :--- | :--- |
| 3.1 | Type checking | `lute check src tests` | ✅ exit 0 |
| 3.2 | Linting | `lute lint src tests` | ✅ exit 0 |
| 3.3 | Formatting | `stylua --check src tests` | ✅ exit 0 |
| 3.4 | Unit tests | `lute run tests/run.luau` | ✅ 157/157 |
| 3.5 | Standalone binary builds | `lute compile src/main.luau --output build/sherpa.exe` | ✅ 8 561 824 B on Windows; Linux asset 10 417 296 B |
| 3.6 | Released binary smoke | `sherpa --version`, `sherpa help` | ✅ `sherpa 0.1.4`; help prints the command overview |
| 3.7 | Templates are embedded | smoke test runs outside the repository, so no `src/templates/` is reachable | ✅ |
| 3.8 | Presets scaffold and run their gates | `init --yes --preset=<name> --editor=none --no-install`, then `check` / `test` / `build` | ✅ all seven presets scaffold; `check`/`build` smoke on `roblox-game`, `lune-app`, `lute-app`, `lute-package`; `lute-app` and `lune-app` starter tests pass |
| 3.9 | Preset-generated `pesde.toml` is accepted | `pesde install` in scaffolded projects | ✅ `roblox-package`, `lute-app`, `lune-package` exit 0 |
| 3.10 | `[tools.rocale]` behavior | `init --test=rocale`, config/argv unit tests, `sherpa test` without IDs, `doctor` | ✅ skeleton written only for the Roblox runner, `rocale-cli` pinned, clear missing-ID and missing-key rows, argv covered by tests |
| 3.11 | Git initialization safety | `init` inside a parent repo and in a fresh directory | ✅ existing/parent repository is untouched; fresh directory gets its first commit |
| 3.12 | Generated templates remain Lune-compatible | `lune-app` `test` and `build` | ✅ Lune 0.10.5 does not parse `const`; templates keep `local` |
| 3.13 | Rokit-compatible zip assets | `sherpa-windows-x86_64.zip` (`sherpa.exe`), `sherpa-linux-x86_64.zip` (`sherpa`, executable bit) | ✅ attached to v0.1.4; the release workflow now publishes both raw and zip assets |
| 3.14 | Rokit installation works | `rokit.toml` with `sherpa = "movloat/sherpa@0.1.4"`, then `rokit install --no-trust-check` | ✅ installed and the shim runs `sherpa 0.1.4`; `rokit add --global movloat/sherpa` also works after trusting the tool |

## 4. CI/CD

| # | Check | Result |
| :--- | :--- | :--- |
| 4.1 | CI workflow for Windows + Ubuntu | ✅ `.github/workflows/ci.yml` |
| 4.2 | Release workflow builds binaries and publishes assets | ✅ `.github/workflows/release.yml` |
| 4.3 | CI run on `main` is green | ✅ run [49664910950](https://github.com/movloat/sherpa/actions/runs/49664910950), commit `28c87b7`: Windows green on the first try; Ubuntu failed only in `Install rokit (unix)` (curl exit 22, GitHub throttling) and passed on rerun |
| 4.4 | Release workflow ran on the `v0.1.4` tag | ✅ run [49664944615](https://github.com/movloat/sherpa/actions/runs/49664944615): linux + windows built, smoke tests passed, `publish release` succeeded |
| 4.5 | Released artifacts are valid | ✅ Windows `sherpa-windows-x86_64.exe` (8 561 824 B, SHA-256 `f09c014d…eaf9`) prints `sherpa 0.1.4`; Linux `sherpa-linux-x86_64` (10 417 296 B, SHA-256 `cbb412f3…dc67`) passed the workflow smoke test; both zip assets are attached to the release |

## 5. Release mechanics

| # | Check | Result |
| :--- | :--- | :--- |
| 5.1 | Version is `0.1.4` everywhere | ✅ `src/version.luau`, `CHANGELOG.md`, release notes |
| 5.2 | Git tag matches the release | ✅ `v0.1.4` at commit `28c87b7` |
| 5.3 | Repository metadata (description, topics) | ✅ carried over from v0.1.3 |
| 5.4 | Release notes | ✅ [docs/release-notes/v0.1.4.md](release-notes/v0.1.4.md), published as the release body |
| 5.5 | Release URL | ✅ <https://github.com/movloat/sherpa/releases/tag/v0.1.4> |

## 6. Known limitations (accepted for v0.1)

1. **Lute only publishes nightly tags** (`1.0.1-nightly.20261210` in the pins) and `process.onSignal`
   lives on that line. Move to stable once `luau-lang/lute` tags a release and re-run the matrix.
2. **`@batteries/*` are vendored** because Lute 1.0.1 does not expose them at runtime.
3. **`fs.watch` is not recursive on Windows**, so the watcher subscribes per directory; a very deep
   tree costs more handles.
4. **No Windows code signing / notarisation yet.** Binaries are unsigned. The SignPath Foundation
   policy, artifact configuration and guarded release-workflow step are prepared, but signing is
   deferred and stays inactive until SignPath is revisited, approved and `SIGNPATH_ENABLED` is set.
5. **`sherpa check` depends on `luau-lsp` platform mode**; projects that mix Roblox and non-Roblox code
   in one tree are out of scope for v0.1.
6. **macOS binary is not shipped.** Build from source on macOS
   (`lute compile src/main.luau --output build/sherpa`) until the runner capacity issue is gone.
7. **`lune build` cannot bundle `require`** (Lune 0.10.5): the standalone binary only works for a
   single-file entrypoint, and `sherpa build` warns about it instead of hiding the limitation.
8. **`sherpa dev` on Lune/Lute reruns the entrypoint synchronously**, so a long-running entrypoint
   blocks the watcher — `sherpa run` exists for those.
9. **`pesde` is not pinned in `rokit.toml`**: rokit asks for trust per tool on install, so sherpa keeps
   the package manager a `PATH` tool (install it once with `rokit add pesde-pkg/pesde`).
10. **`[tasks]` are shell command lines.** They run through `cmd /c` / `sh -c`, and forwarded
    arguments are quoted only when they contain characters outside a conservative safe set — the same
    contract as `npm run` / `cargo` wrappers. A task that calls `sherpa build` is not detected as
    recursion.
11. **`rocale` tests need Roblox Open Cloud**: `[test].runner = "rocale"` is Roblox-only, requires
    `[tools.rocale]` with a universe/place ID and a `ROBLOX_API_KEY` (or `--apiKey`); it is not a
    local runner.

## 7. Follow-ups after the release

* Pin `sherpa` itself in `rokit.toml` (needs the release assets to be rokit-resolvable).
* Distribution priority: publish the Linux install script, WinGet (`movloat.sherpa`) and the
  Homebrew tap; keep Rokit as the recommended install path.
* Release workflow: cache rokit tool downloads to speed up matrix builds.
* SignPath Foundation: revisit later; signing is deferred while distribution work is prioritized.
* Roadmap tracks after the MVP: tasks, external subcommands/plugins, workspaces, plugin registry.
* `sherpa logs`, Zed/Neovim editor integrations and incremental caching are minor releases, not
  roadmap gates.
* macOS binary once the runner capacity issue is gone.
* Revisit `lune build` once Lune learns to bundle `require` in standalone builds.
