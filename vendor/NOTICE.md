# Vendored third-party code

## `vendor/batteries/`

Snapshots of the `batteries` library from [luau-lang/lute](https://github.com/luau-lang/lute)
(branch `primary`), copied at 2026-12-12. Upstream license: MIT — see [`LICENSE.lute`](LICENSE.lute).

Why vendored: Lute `1.0.1-nightly.20261210` ships these libraries in its repository
but does not expose them to scripts at runtime — `require("@batteries/toml")` fails with
`@batteries is not a valid alias`. The `.luaurc` alias `batteries` points here instead.

Files and the reason each one is needed:

| File | Needed by |
| :--- | :--- |
| `toml.luau` | `sherpa.toml` parsing (`@batteries/toml`) |
| `richterm.luau` | ANSI styling of CLI output |
| `cli.luau` | argument/flag parsing helpers |
| `collections/deque.luau` | `@std/fs` and `@std/test/runner` require it internally |

Do not reformat or "fix" these files: they are kept byte-identical to upstream so they
can be re-synced by re-copying. `vendor/` is listed in `.styluaignore`.

### Re-syncing

```powershell
$base = "https://raw.githubusercontent.com/luau-lang/lute/primary/batteries"
Invoke-WebRequest "$base/toml.luau" -OutFile vendor/batteries/toml.luau
Invoke-WebRequest "$base/richterm.luau" -OutFile vendor/batteries/richterm.luau
Invoke-WebRequest "$base/cli.luau" -OutFile vendor/batteries/cli.luau
Invoke-WebRequest "$base/collections/deque.luau" -OutFile vendor/batteries/collections/deque.luau
```
