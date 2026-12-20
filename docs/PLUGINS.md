# Plugins & External Subcommands

Sherpa can be extended with standalone executables named `sherpa-<name>`. Plugins are ordinary OS processes—they can be written in **any programming language** (Luau/Lute, Rust, Go, C++, Python, etc.) as long as they compile or package into an executable binary and consume Sherpa's read-only context contract.

---

## How Discovery & Execution Work

When you run `sherpa <name> [args...]`, if `<name>` is not a built-in command, Sherpa searches for `sherpa-<name>` in the following order:

1. **Project-local:** `.sherpa/bin/sherpa-<name>` (useful for repo-specific tools or compiled Lute scripts).
2. **Global:** Any directory in your system `PATH`.

*(On Windows, Sherpa automatically resolves `.exe`, `.cmd`, `.bat`, and `.com` extensions.)*

**Execution behavior:**
* Raw arguments after `<name>` are forwarded untouched (no shell escaping issues).
* `stdin`, `stdout`, and `stderr` are inherited directly (full TTY support for interactive prompts/TUIs).
* The working directory remains the caller's current directory.
* The plugin's exit code becomes `sherpa`'s exit code.
* Discovered plugins appear automatically under `External commands:` in `sherpa help`.

---

## Configuration (`[plugins.<name>]`)

Store plugin-specific settings in `sherpa.toml` under `[plugins.<name>]`. Sherpa validates only that the section is a valid TOML table—its internal schema is completely owned by your plugin.

```toml
[plugins.deploy]
universe_id = 123456789
place_id = 987654321
channel = "production"
```

When the user runs `sherpa deploy`, Sherpa serializes `[plugins.deploy]` as JSON and passes it via `SHERPA_PLUGIN_CONFIG`.

---

## Context Contract (`SHERPA_*` Environment Variables)

When invoked inside a valid Sherpa project, the following read-only environment variables are injected into the plugin process:

| Variable | Description |
| :--- | :--- |
| `SHERPA_MANIFEST_PATH` | Absolute path to `sherpa.toml`. |
| `SHERPA_PROJECT_ROOT` | Absolute path to the project root directory. |
| `SHERPA_PROJECT_NAME` | Normalized `[project].name`. |
| `SHERPA_RUNTIME` | `roblox`, `lune`, or `lute`. |
| `SHERPA_TARGET` | `game`, `plugin`, `package`, or `general`. |
| `SHERPA_SRC_DIR` | Absolute path to `[project].src`. |
| `SHERPA_ENTRY` | Absolute path to `[project].entry`. |
| `SHERPA_CACHE_DIR` | Absolute path to `.sherpa/`. |
| `SHERPA_SOURCEMAP_PATH` | Absolute path to `sourcemap.json` *(Roblox runtime only)*. |
| `SHERPA_BIN` | Absolute path to the invoking `sherpa` executable. |
| `SHERPA_SYNC_NEEDED` | `"1"` if generated files are stale or missing; `"0"` otherwise. |
| `SHERPA_PLUGIN_CONFIG` | JSON string of `[plugins.<name>]`, or `"{}"` if not configured. |

> **Important notes for plugin authors:**
> * **Outside a project:** If `sherpa <name>` is run outside a project (or when `sherpa.toml` has syntax errors), the binary from `PATH` still runs, but project-specific `SHERPA_*` variables are omitted.
> * **Stale files:** `SHERPA_*` is a read-only snapshot, not a lock. If `SHERPA_SYNC_NEEDED=1` and your plugin relies on `.luaurc`, `default.project.json`, or `sourcemap.json`, run `sherpa sync` first.
> * **Untrusted config:** Validate `SHERPA_PLUGIN_CONFIG` against your expected schema before using it.

---

## Structured Metadata (`sherpa metadata`)

For complex plugins that need resolved build profiles (with `inherits` already applied), tool configs, or task definitions, invoke `sherpa metadata --format-version=1` from your plugin:

```bash
sherpa metadata --format-version=1
```

It prints deterministic JSON (sorted keys) containing:
* `format_version`: `1`
* `project`, `aliases`, `editor`, `build` (with `dev`, `prod`, and custom profiles fully resolved), `tasks`, `hooks`, `test`, `check`, `tools` (tool options), `tool_pins` (effective Rokit pins) and `packages`
* `plugins`: all raw `[plugins.<name>]` tables
* `paths`: absolute paths to root, manifest, `.sherpa/`, `src`, `entry`, `sourcemap.json`, generated Rojo project files, `globalTypes.d.luau`, `state.json`, and package directories

---

## Security & Trust Model

* **No sandboxing:** Plugins run as standard child processes with the invoking user's OS permissions.
* **Community Registry Guidelines:** Official submission rules and manifest requirements for `subcommands/` (open-source requirement, reproducible release artifacts, no malicious behavior, and network/filesystem disclosure) will be enforced upon the **Plugin Registry** release. Until then, only install `sherpa-<name>` binaries from authors you trust.
