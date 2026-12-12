# Release checklist

Gate for a public release. Every item was executed on 2026-12-12 against the working tree that was
pushed for v0.1.3 (the tasks / build profiles / external commands release); commands are listed so
the check can be repeated.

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
| 2.2 | Relative markdown links resolve | ✅ checked programmatically |
| 2.3 | README covers install (bash and PowerShell `PATH` setup), commands and building from source | ✅ |
| 2.4 | CHANGELOG has a `v0.1.0` section | ✅ |
| 2.5 | Specification is current | ✅ `docs/AGENT_SPEC.md` |
| 2.6 | CLI output is in English | ✅ all user-facing strings in `src/` and `tests/` are English; no Cyrillic left outside vendored code |
| 2.7 | README documents presets, the bootstrap steps and every config key | ✅ preset table, "what `init` does" list, `sherpa.toml` example and key table include `project.entry`, `[editor].extensions/tasks`, `[check].lute` |

## 3. Build and quality

| # | Check | Command | Result |
| :--- | :--- | :--- | :--- |
| 3.1 | Type checking | `lute check src tests` | ✅ exit 0 |
| 3.2 | Linting | `lute lint src tests` | ✅ exit 0 |
| 3.3 | Formatting | `stylua --check src tests` | ✅ exit 0 |
| 3.4 | Unit tests | `lute run tests/run.luau` | ✅ 143/143 |
| 3.5 | Standalone binary builds | `lute compile src/main.luau --output build/sherpa` | ✅ 8.56 MB |
| 3.6 | Binary smoke in a clean directory | `sherpa --version`, `sherpa help`, `sherpa help build`, `init --yes`, `sync`, `build --dev`, `check`, `doctor` | ✅ all exit 0; `help nope` exits 2 with a message |
| 3.7 | Templates are embedded | smoke test runs outside the repository, so no `src/templates/` is reachable | ✅ |
| 3.8 | Generated project text is English | scaffolded `src/shared/greeting.luau`, `rokit.toml`, `pesde.toml` read back | ✅ `Hello, {name}!` and English comments |
| 3.9 | CLI output is ASCII-only | `sherpa help > help.txt` then scan for bytes above 127 | ✅ 0 non-ASCII bytes, so legacy code pages (437/866/1251) render it correctly |
| 3.10 | Prompts accept typed answers | `printf 'y\ndemo2\n1\n1\n2\n' \| sherpa init .` in a directory with an existing `sherpa.toml` | ✅ overwrite accepted, name/target/editor applied |
| 3.11 | pesde accepts the generated manifest | `pesde install` in a scaffolded project, then `sherpa add movloat/sentinelnet` and `sherpa install` | ✅ exit 0, dependency downloaded |
| 3.12 | pesde packages reach the DataModel | `sherpa dev`, connect the Rojo plugin in Studio, inspect `ReplicatedStorage.Packages` | ✅ `.pesde` folder and `sentinelnet` ModuleScript; `require` returns a table |
| 3.13 | `sherpa build` does not disturb `sherpa dev` | run `build` and `check` while `dev` serves, then save a file under `src/` | ✅ Rojo keeps serving, the live edit arrives in Studio |
| 3.14 | Every preset creates a project that passes its own gates | `init --yes --preset=<name>`, then `check`, `test`, `run`, `build`, `doctor` | ✅ `roblox-game`, `lune-app`, `lute-app` end-to-end; all seven presets have a template |
| 3.15 | `rokit.toml` follows the preset | read back after `init` | ✅ Lute: `lute`, `luau-lsp`, `stylua`; Lune: `lune` instead of `lute`; Roblox: `rojo` + `darklua` + the `[test]` runner; no `rojo` outside Roblox |
| 3.16 | The toolchain installs itself | `init` without `--no-install` in an empty directory | ✅ `rokit install --no-trust-check` resolved the pinned tools; `--no-install` skips the step |
| 3.17 | Runtime typedefs land in `.luaurc` | `init --preset=lute-app`, then read `.luaurc` and run `lute check` | ✅ `std`/`lute`/`transform`/`lint` aliases point at `~/.lute/typedefs/<version>`; `lute check` exit 0 |
| 3.18 | Lune and Lute builds produce a working artifact | `build.prod.output`, then run the binary | ✅ `lute compile` binary prints the greeting; `lune build` binary prints the greeting (single-file entrypoint) |
| 3.19 | VS Code files are written and merged | `init --editor=vscode`, then a second `sync` | ✅ `settings.json`, `extensions.json`, `tasks.json`; the second `sync` reports no changes |
| 3.20 | Space-separated flags work | `init --yes --preset lute-app --no-install --editor none` | ✅ no stray `lute/` directory; unknown values exit 2 with a message |
| 3.21 | `[tasks]` run and list | `sherpa task` on a project with three tasks, then `sherpa task <name> -- args` | ✅ listing shows commands, watch globs and hooks; forwarded arguments arrive |
| 3.22 | Lifecycle hooks fire | `sherpa build` with `pre_build` + `post_build` | ✅ both tasks ran around the artifact; a failing hook aborts the command with its exit code |
| 3.23 | Watched task inside `sherpa dev` | `sherpa dev`, then touch `data/balance.json` | ✅ the watched task ran without restarting the entrypoint |
| 3.24 | Build profiles | `sherpa build --profile=staging` | ✅ `.sherpa/darklua.staging.json` written (9 rules), `build/staging.exe` produced; `--profile=nope` exits 2 listing `dev, prod, staging` |
| 3.25 | External subcommands | `.sherpa/bin/sherpa-hello.cmd`, then `sherpa hello a b` | ✅ plugin ran with both arguments, exit code 3 propagated, `sherpa help` listed it under `External commands:` |

## 4. CI/CD

| # | Check | Result |
| :--- | :--- | :--- |
| 4.1 | CI workflow for Windows + Ubuntu | ✅ `.github/workflows/ci.yml` |
| 4.2 | Release workflow builds binaries and publishes assets | ✅ `.github/workflows/release.yml` |
| 4.3 | CI run on `main` is green | ✅ both jobs green on `48990936682` (`1c49174`). The first run of the release commit (`48990827785`) failed only on Ubuntu: the new plugin-candidate test asserted the Windows filename list unconditionally; `1c49174` gave `External.candidates` an `isWindows` parameter, like `Runner.shellArgv` |
| 4.4 | Release workflow ran on the `v0.1.3` tag | ✅ run `48990988407`: linux + windows built, `publish release` succeeded |
| 4.5 | Released artifact is valid | ✅ downloaded `sherpa-windows-x86_64.exe` (8 557 841 B), SHA-256 `9a294368…030e72` matches the API digest, `--version` prints `sherpa 0.1.3`, and the released binary ran `init --preset=lute-app`, `task hello`, `build --profile=demo` (produced `build/demo.exe`) and an `.sherpa/bin/sherpa-hi` plugin in an empty directory |

Notes from the first release attempt (fixed in the repository):

* the rokit installer must be piped to `bash`, not `sh` (Ubuntu's `dash` chokes on the script);
* `lute compile --output build/sherpa` writes exactly that path, without an `.exe` suffix, so Windows
  jobs compile to `build/sherpa.exe` explicitly and the compile step is split per OS;
* `macos-latest` (arm64) stayed queued and then failed, blocking the release job — macOS was removed
  from the matrix for this release and is tracked as a follow-up;
* one Ubuntu run stopped before any project step: `curl` of the rokit installer returned HTTP 403
  (GitHub throttling on a shared runner IP). A re-run was green, so it is infrastructure, not the
  workflow.

## 5. Release mechanics

| # | Check | Result |
| :--- | :--- | :--- |
| 5.1 | Version is `0.1.3` everywhere | ✅ `src/version.luau`, `CHANGELOG.md` |
| 5.2 | Git tag matches the release | ✅ `v0.1.3` |
| 5.3 | Repository metadata (description, topics) | ✅ set through `gh repo edit` |
| 5.4 | Release notes | ✅ [docs/release-notes/v0.1.3.md](release-notes/v0.1.3.md), published as the release body |
| 5.5 | Release URL | ✅ <https://github.com/movloat/sherpa/releases/tag/v0.1.3> |

## 6. Known limitations (accepted for v0.1)

1. **Lute only publishes nightly tags** (`1.0.1-nightly.20261210` in the pins) and `process.onSignal`
   lives on that line. Move to stable once `luau-lang/lute` tags a release and re-run the matrix.
2. **`@batteries/*` are vendored** because Lute 1.0.1 does not expose them at runtime.
3. **`fs.watch` is not recursive on Windows**, so the watcher subscribes per directory; a very deep
   tree costs more handles.
4. **No Windows code signing / notarisation.** Binaries are unsigned.
5. **`sherpa check` depends on `luau-lsp` platform mode**; projects that mix Roblox and non-Roblox code
   in one tree are out of scope for v0.1.
6. **macOS binary is not shipped.** The build job was dropped from the release matrix because
   GitHub's `macos-latest` (arm64) runners were capacity-limited and blocked publishing. Build from
   source on macOS (`lute compile src/main.luau --output build/sherpa`) until the follow-up lands.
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

## 7. Follow-ups after the release

* Pin `sherpa` itself in `rokit.toml` (needs the release assets to be rokit-resolvable).
* Release workflow: cache rokit tool downloads to speed up matrix builds.
* `sherpa logs` and Zed/Neovim editor integrations (v0.2).
* `[workspace]` support (v0.3) and incremental check/build caching (v0.4).
* macOS binary once the runner capacity issue is gone.
* Revisit `lune build` once Lune learns to bundle `require` in standalone builds.
