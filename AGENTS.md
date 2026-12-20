# sherpa

A CLI orchestrator for Luau and Roblox projects: one `sherpa.toml` instead of hand-maintained
`default.project.json`, `.darklua.json`, `stylua.toml`, `.luaurc`, `luau-lsp` settings and a
multi-watcher dev pipeline.

## Rules for agents working in this repository

1. Load the relevant skills before starting work.
2. Use the Firecrawl MCP for web search (when connected).
3. Strict typing comes from `.luaurc` (`"languageMode": "strict"`); do not add `--!strict`
   directives to `.luau` files.
4. Lint with `lute lint`.
5. Format with `stylua`.
6. Minify with `darklua` before shipping code.
7. Ship code through Rojo (`sherpa build` / `sherpa dev`).

## Gates

Every change must keep these green:

```powershell
lute check src tests
lute lint src tests
stylua --check src tests
lute run tests/run.luau
lute compile src/main.luau --output build/sherpa
```

## Project docs

* [README.md](README.md) — overview, installation and documentation index
* [CONTRIBUTING.md](CONTRIBUTING.md) — architecture, local setup and quality gates
* [docs/COMMANDS.md](docs/COMMANDS.md) — command reference
* [docs/CONFIG.md](docs/CONFIG.md) — `sherpa.toml` reference
* [docs/PLUGINS.md](docs/PLUGINS.md) — plugin and external subcommand contract
* [docs/AGENT_SPEC.md](docs/AGENT_SPEC.md) — specification and release sections
* [docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md) — release gate
