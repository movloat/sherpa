# Sherpa — Концепт CLI-оркестратора для экосистемы Luau и Roblox

## 1. Миссия и решаемая проблема

В современной Luau/Roblox-разработке проект требует ручной настройки и постоянной синхронизации целого зоопарка инструментов и конфигов: `default.project.json`, `.darklua.json`, `stylua.toml`, `.luaurc`, `pesde.toml`, настроек `luau-lsp` и редактора, а также сложного dev-пайплайна из нескольких параллельных вотчеров.

**Sherpa** — это единая точка правды (Single Source of Truth) и оркестратор пайплайна для проектов на Luau. Разработчик описывает проект в одном минималистичном файле `sherpa.toml`, а `sherpa` берет на себя генерацию конфигов, настройку IDE, резолв путей в Roblox DataModel, запуск dev/build-цикла, статические проверки и CI.

---

## 2. Ключевые принципы архитектуры

1. **Single Source of Truth (`sherpa.toml`):** один человекочитаемый файл конфига с умными дефолтами (Convention over Configuration) и секциями `[tools.*]` (Escape Hatches) для переопределения параметров нижележащих утилит.
2. **Гибридная чистота репозитория:**
   * В папке `.sherpa/` (в `.gitignore`) хранятся все генерируемые и временные артефакты (`sourcemap.json`, `build.project.json`, `darklua.*.json`, `dist/`, `state.json`, кэш `globalTypes.d.luau`).
   * В корне проекта остаются только обязательные файлы экосистемы (`pesde.toml`, `pesde.lock`, `.luaurc`, `stylua.toml`, `default.project.json`), которые в VS Code автоматически сворачиваются под `sherpa.toml` через `explorer.fileNesting`.
3. **Управляемый пайплайн без гонок:** `sherpa dev` не запускает вотчеры вслепую параллельно, а контролирует порядок шагов (`fs.watch` -> debounce -> `rojo sourcemap` при изменении структуры -> `darklua process` -> `rojo serve`).
4. **Пакетный менеджер без изобретения велосипеда (v0.1):** работа с зависимостями делегируется `pesde` с автоматическими post-hook'ами (обновление `.luaurc` и `sourcemap.json`).
5. **Нативный стек (Lute):** утилита пишется на Luau под рантайм **Lute** и компилируется в единый автономный бинарник через `lute compile`. Это позволяет переиспользовать знания экосистемы и в будущем подключить `@std/syntax` для анализа кода и починки типов пакетов.

---

## 3. Поддерживаемые рантаймы и таргеты

| Рантайм (`runtime`) | Допустимые таргеты (`target`) | Особенности пайплайна |
| :--- | :--- | :--- |
| `roblox` | `game`, `plugin`, `package` | Rojo (`sourcemap`, `serve`, `build`), Darklua (`convert_require` в DataModel), `globalTypes.d.luau` |
| `lune` | `general`, `package` | Прямой запуск через `lune`, `.luaurc`-алиасы, опциональный `darklua` для сборки |
| `lute` | опционально (`general`, в будущем `package`) | Нативный запуск через `lute`, `.luaurc`-алиасы |

---

## 4. Интерфейс CLI

| Команда | Назначение |
| :--- | :--- |
| `sherpa init` | Интерактивный мастер создания проекта: выбор рантайма -> автодетекция редактора (с пропуском) -> таргет -> скаффолдинг -> `sync` -> `git init` и первый коммит. |
| `sherpa sync` | Генерация/обновление всех конфигов (`.luaurc`, `stylua.toml`, `rojo`, `darklua`) и безопасный патч настроек IDE. Запускается автоматически при изменении `sherpa.toml`. |
| `sherpa dev` | Dev-режим: первичный билд + `rojo serve` + умный вотчер `src/` с пересборкой путей через `darklua`. |
| `sherpa build [--dev]` | Разовая сборка. По умолчанию `prod`-профиль (минификация, инлайн констант, сборка `.rbxl`/`.rbxm`). |
| `sherpa check` | Статический контроль качества: `stylua --check` + `luau-lsp analyze` (с `sourcemap.json` и `globalTypes.d.luau`). |
| `sherpa test [-- args]` | Запуск тестов через настроенный раннер (`lune`, `lute`, `rocale`). |
| `sherpa ci` | Строгий fail-fast пайплайн для CI: `pesde install --locked` -> `sync` -> `check` -> `test` -> `build`. |
| `sherpa doctor` | Диагностика окружения: наличие и версии бинарников, валидность конфигов, проверка плагина Rojo в Studio, конфликты в настройках IDE. |
| `sherpa hooks install` | Безопасная установка Git `pre-commit` хука (вызывает `sherpa check`) с поддержкой существующих хуков и `uninstall`. |
| `sherpa add / install / upgrade` | Проброс команд в `pesde` с сохранением TTY + post-hook обновления `.luaurc` и `sourcemap.json`. |

---

## 5. Схема `sherpa.toml`

```toml
[project]
name = "my-project"
runtime = "roblox"            # "roblox" | "lune" | "lute"
target = "game"               # roblox: game|plugin|package; lune: general|package; lute: optional
src = "src"                   # default: "src"

[aliases]
shared = "src/shared"
server = "src/server"
client = "src/client"

[editor]
type = "vscode"               # "vscode" | "zed" | "neovim" | "none"
nesting = true                # default: true

[build.dev]
sourcemap = true

[build.prod]
minify = true
inline_constants = true
define = { DEV = false }
output = "build/game.rbxl"

[test]
runner = "lune"               # "lune" | "lute" | "rocale"
entrypoint = "tests/init.luau"

[check]
strict = true
format = true

# Опциональные Escape Hatches (мерджатся поверх дефолтов)
[tools.stylua]
column_width = 100
indent_type = "Spaces"
indent_width = 4

[tools.darklua]
extra_rules = []

[tools.rojo]
port = 34872
```

---

## 6. Дорожная карта (Roadmap)

* **v0.1 (MVP Prototype):** `sherpa.toml`, `init`, `sync` (вкл. VS Code JSONC-патчер и fileNesting), `dev`, `build`, `check`, `test`, `ci`, `doctor`, `hooks`, форвардинг `pesde`.
* **v0.2 (QoL & DX):** расширенная поддержка редакторов (Zed, Neovim), команда `sherpa logs` (чтение и форматирование логов Roblox Studio), управление версиями тулчейна (интеграция с `rokit` / `foreman`).
* **v0.3 (Unified Package Layer):** адаптер реестров (`wally` + `pesde` + `git`), автоматическое лечение экспортируемых типов (`.d.luau`) на базе `@std/syntax` из Lute.