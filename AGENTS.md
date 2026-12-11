# sherpa

A CLI orchestrator for Luau and Roblox projects: one `sherpa.toml` instead of hand-maintained
`default.project.json`, `.darklua.json`, `stylua.toml`, `.luaurc`, `luau-lsp` settings and a
multi-watcher dev pipeline.

## Rules for agents working in this repository

1. Load the relevant skills before starting work.
2. Use the Firecrawl MCP for web search (when connected).
3. Lint with `lute lint`.
4. Format with `stylua`.
5. Minify with `darklua` before shipping code.
6. Ship code through Rojo (`sherpa build` / `sherpa dev`).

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

* [docs/CONCEPT.md](docs/CONCEPT.md) — concept and roadmap
* [docs/AGENT_SPEC.md](docs/AGENT_SPEC.md) — v0.1 specification
* [docs/PLAN.md](docs/PLAN.md) — readiness plan and engine deviations
* [docs/DECISIONS.md](docs/DECISIONS.md) — decisions and deviations from the spec
* [docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md) — release gate
* [docs/acceptance/README.md](docs/acceptance/README.md) — Roblox Studio acceptance
