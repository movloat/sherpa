# sherpa

CLI-оркестратор для проектов на Luau и Roblox: один `sherpa.toml` вместо зоопарка
`default.project.json`, `.darklua.json`, `stylua.toml`, `.luaurc`, настроек `luau-lsp`
и ручного dev-пайплайна из нескольких вотчеров.

Написан на Luau под рантайм [Lute](https://github.com/luau-lang/lute) и собирается
в единый standalone-бинарник через `lute compile`.

Документы:

* [docs/CONCEPT.md](docs/CONCEPT.md) — концепт и дорожная карта
* [docs/AGENT_SPEC.md](docs/AGENT_SPEC.md) — техническое задание v0.1
* [docs/PLAN.md](docs/PLAN.md) — план подготовки и расхождения ТЗ с движком
* [docs/DECISIONS.md](docs/DECISIONS.md) — принятые решения по инфраструктуре

## Быстрый старт

```powershell
# новый проект (интерактивно)
sherpa init

# новый проект в скрипте/CI (без вопросов)
sherpa init . --yes --name=demo --runtime=roblox --target=game --editor=none

cd demo
sherpa dev            # cold start + rojo serve + вотчер src/
sherpa build          # prod-сборка в .sherpa/dist (+ .rbxl, если задан build.prod.output)
sherpa check          # stylua --check + luau-lsp analyze
sherpa test           # раннер из секции [test]
sherpa ci             # pesde install → sync → check → test → build
sherpa doctor         # диагностика окружения
```

## Команды (v0.1)

| Команда | Назначение |
| :--- | :--- |
| `sherpa init` | интерактивный мастер создания проекта |
| `sherpa sync` | генерация/обновление конфигов и настроек IDE |
| `sherpa dev` | cold start + `rojo serve` + вотчер `src/` |
| `sherpa build [--dev]` | разовая сборка (`darklua`, при `roblox` — ещё `rojo build`) |
| `sherpa check` | `stylua --check` + `luau-lsp analyze` |
| `sherpa test [-- args]` | запуск тестов через настроенный раннер |
| `sherpa ci` | fail-fast пайплайн для CI |
| `sherpa doctor` | диагностика окружения |
| `sherpa hooks install\|uninstall` | Git `pre-commit` хук |
| `sherpa add\|install\|upgrade` | проброс в `pesde` с post-hook `sync` |

## Разработка

Требуется [rokit](https://github.com/rojo-rbx/rokit) — вся версия тулчейна закреплена в
[rokit.toml](rokit.toml).

```powershell
rokit install          # lute, stylua, darklua, luau-lsp, rojo
lute setup             # typedefs @std/* и @lute/* для luau-lsp
lute check src tests   # типы (--!strict)
lute lint src tests    # линтер
stylua --check src tests
lute run tests/run.luau
lute compile src/main.luau --output build/sherpa.exe
```

### Vendored-код

`vendor/batteries/` — снимок библиотеки `batteries` из репозитория Lute (MIT).
Подробности и инструкция по пересинхронизации: [vendor/NOTICE.md](vendor/NOTICE.md).
