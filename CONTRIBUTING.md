# Contributing to sherpa

Thanks for helping improve sherpa. This guide covers the development setup, the checks a change must
pass, and where new functionality belongs.

## Read first

* [README.md](README.md) — what sherpa does and how to install it.
* [docs/CONCEPT.md](docs/CONCEPT.md) — architecture, extensibility model and roadmap.
* [docs/AGENT_SPEC.md](docs/AGENT_SPEC.md) — the implementation specification.
* [docs/CONFIG.md](docs/CONFIG.md) and [docs/COMMANDS.md](docs/COMMANDS.md) — user-facing references.
* [docs/CODE_SIGNING_POLICY.md](docs/CODE_SIGNING_POLICY.md) — release signing policy.
* [packaging/README.md](packaging/README.md) — WinGet, Homebrew tap and `install.sh` setup.

For a large change or a new command, open an issue first. It is easier to agree on the right layer
than to move a feature afterwards.

## Where a feature belongs

Sherpa deliberately separates project automation into three layers:

| Layer | Mechanism | Use it for |
| :--- | :--- | :--- |
| Toolchain | `rokit.toml` | Reproducible versions of compilers, linters, runtimes and other tools. |
| Workflow | `[tasks]`, `[hooks]` | Project-specific commands, code generation, asset pipelines and watch globs. |
| CLI extensions | `sherpa-<name>` in `.sherpa/bin/` or `PATH` | Standalone and global workflows that should not live in the core binary. |

Before adding a built-in command or config section, check the layer:

1. **Core (`src/`)**: only for the common Luau/Roblox/Lune/Lute workflow, or when several tools must
   be coordinated (for example `rojo sourcemap` -> darklua -> `rojo serve`).
2. **Rokit + `[tasks]`**: do not add wrappers for third-party tools (Asphalt, Mantle, Blink, Lune
   scripts and similar) when a `rokit.toml` pin and a task or hook are enough.
3. **External subcommand**: a standalone workflow such as deployment, telemetry, studio-specific
   scaffolding or an experimental tool belongs in its own executable named `sherpa-<name>`.

## Development setup

Install the pinned toolchain with [Rokit](https://github.com/rojo-rbx/rokit):

```bash
rokit install
lute setup
```

## Quality gates

Every change must keep these commands green:

```bash
lute check src tests
lute lint src tests
stylua --check src tests
lute run tests/run.luau
lute compile src/main.luau --output build/sherpa
```

Use `stylua src tests` to format. Add tests under `tests/` for changed behavior; the suite lives in
`tests/run.luau`.

## Language and style

Write **Luau**, not Lua. The current Lute pin is `1.0.1-nightly.20261210`, which embeds **Luau
0.748** (upstream commit `3d91c9d5`). Use modern Luau supported by that version and by the libraries
available in the pinned runtime, rather than legacy Lua idioms or newer syntax the pinned compiler
does not accept. When the Lute pin changes, update this note.

Strict typing comes from `.luaurc` (`"languageMode": "strict"`); do not add per-file `--!strict`
directives. Keep generated templates compatible with the runtimes they target: core code and
templates may have different syntax limits, so test a template through its runtime before shipping
it.

User-facing output and documentation are in English. Error messages should name the section, key or
file involved and suggest the next step.

## Making a change

* Keep pull requests focused. Add or update tests for the behavior you change.
* Update the relevant reference when a command, flag or config key changes:
  [docs/COMMANDS.md](docs/COMMANDS.md), [docs/CONFIG.md](docs/CONFIG.md) or the README.
* Add a line under `Unreleased` in [CHANGELOG.md](CHANGELOG.md) for a user-visible change. Do not
  bump the version or create a release tag in an ordinary pull request.
* Follow the prefixes already used in the history: `feat:`, `fix:`, `docs:`, `ci:`, `test:` and
  `chore:`.
* External pull requests are reviewed by a maintainer before merge. There is no CLA or DCO
  requirement; contributions are accepted under the repository's MIT license.

## External subcommands and plugins

Plugins are ordinary executables, not a new language runtime. To add one:

1. Name the executable `sherpa-<name>` (on Windows `.exe`, `.cmd`, `.bat` and `.com` are tried) and
   put it in `.sherpa/bin/` for a project-local tool or on `PATH` for a global one.
2. `sherpa <name> [args...]` forwards the raw argument tail, inherits stdio and returns the plugin's
   exit code. The working directory stays the caller's current directory.
3. Store plugin-specific configuration under `[plugins.<name>]` in `sherpa.toml`. Sherpa validates
   only that the section is a table; the schema belongs to the plugin.
4. When a valid project is present, sherpa exports read-only context to the child process. The full
   list is in [docs/COMMANDS.md](docs/COMMANDS.md#sherpa-name-external-commands); the most useful
   values are `SHERPA_PROJECT_ROOT`, `SHERPA_RUNTIME`, `SHERPA_SRC_DIR`, `SHERPA_CACHE_DIR`,
   `SHERPA_SOURCEMAP_PATH` for Roblox, and `SHERPA_PLUGIN_CONFIG` (the current plugin's table as
   JSON). `SHERPA_SYNC_NEEDED` is `1` when generated files should be refreshed with `sherpa sync`.
5. `sherpa metadata --format-version=1` exposes the same normalized data as JSON, including resolved
   build profiles and raw plugin tables.

Outside a valid project the command still runs from `PATH`, but no project-specific `SHERPA_*`
variables are injected. Plugins run with the user's permissions and are not sandboxed; document any
network or filesystem behavior they add.

When changing this contract, update both the implementation and the command reference, and add or
adjust tests.

## Security

Please report suspected vulnerabilities privately to the maintainer before opening a public issue.
Include the affected version, reproduction steps and impact.

## License

Sherpa is released under the MIT license. See [LICENSE](LICENSE) and [vendor/NOTICE.md](vendor/NOTICE.md)
for vendored code.
