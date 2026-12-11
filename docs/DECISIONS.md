# Принятые решения

Фиксирует договорённости по инфраструктуре и технические отклонения от `docs/AGENT_SPEC.md`.
Отклонения помечены ссылкой на пункт плана (`PLAN.md §3.x`).

## Организация репозитория

| # | Вопрос | Решение |
| :--- | :--- | :--- |
| Q1 | Какие файлы тулчейна трекать | `rokit.toml`, `.luaurc`, `stylua.toml`, `.styluaignore`, `vendor/` — **трекаются**. Локально остаются `.vscode/`, `.agents/`, `.env` |
| Q3 | `sherpa.toml` в самом репозитории `sherpa` | **Нет.** Инструмент не управляется сам собой; проверка сценариев — через `tests/fixtures/*` |
| Q5 | Публикация бинарников в Releases | Позже, отдельной задачей после стабилизации v0.1 |
| Q6 | Версия Lute | Пиним **nightly** `luau-lang/lute@1.0.1-nightly.20261210`: только в ней есть `process.onSignal` и `fs.move`. Переход на стабильный `1.0.1`, когда выйдет, с прогоном матрицы |

## Технические решения

1. **`@batteries/*` — vendor, не зависимость (PLAN §3.1).** Lute 1.0.1-nightly не отдаёт
   batteries в рантайме (`@batteries is not a valid alias`), хотя они лежат в его репозитории.
   Копируем `toml`, `richterm`, `cli`, `collections/deque` в `vendor/batteries/` и заводим в
   `.luaurc` алиас `batteries` → `./vendor/batteries`. `collections/deque` нужен не нам,
   а самим `@std/fs` и `@std/test/runner` — без него они не грузятся.
2. **TOML на запись — свой, на чтение — vendored (PLAN §3.1).** `@batteries/toml.deserialize`
   подходит для `sherpa.toml`, но его `serialize` теряет вложенность (проверено), поэтому
   генерация `stylua.toml`/`sherpa.toml` идёт через `src/utils/toml_writer.luau`.
3. **Sourcemap в корне проекта (PLAN §3.5).** `darklua` резолвит `filePaths` sourcemap
   относительно директории самого sourcemap: из `.sherpa/` конвертация `require` молча
   ломается. Пишем `sourcemap.json` в корень и передаём `"rojo_sourcemap": "sourcemap.json"`.
4. **Формат — только `stylua` (PLAN §3.9).** Экспериментальный `lute format` не нормализует
   отступы и не используется ни в CI, ни в `sherpa check`. Линт — `lute lint`.
5. **Тесты — `@std/test` + `lute run tests/run.luau` (PLAN §3.8).** Команды `lute test` нет.
6. **`process.onSignal` вместо эвристик (PLAN §3.3).** `sherpa dev` штатно закрывает вотчеры
   по `SIGINT`/`SIGTERM`/`SIGBREAK`; всех детей запускаем с `stdio = "inherit"`.
7. **`luau-lsp` для lute/lune — с `--platform=standard` (PLAN §3.6).** По умолчанию анализ
   идёт в режиме `roblox`; для `roblox`-рантайма передаём `--sourcemap` и `--definitions`.
8. **Файлы проекта — только через `writeIfChanged`.** Повторный `sync` не должен трогать
   диск, иначе переиндексируются `luau-lsp` и `rojo`.

---

## Реализация v0.1: отклонения от структуры ТЗ

1. **Переименованы `init.luau`-модули:** `src/commands/init.luau` → `src/commands/create.luau`,
   `src/editors/init.luau` → `src/editors/editors.luau`, `src/templates/init.luau` → `src/templates/templates.luau`.
   Причина: в Lute 1.0.1 модуль `init.luau` внутри директории становится «листовым» — его нельзя
   потребовать по алиасу (`could not resolve child component "init"`), а относительные
   `require("./child")` из него не резолвятся. Проверено на 1.0.0 и 1.0.1-nightly.
2. **Шаблоны используют alias-require** (`require("@shared/greeting")`), а не `../shared/greeting`:
   в Roblox-режиме `luau-lsp` трактует относительный путь как путь инстанса и падает с
   `Unknown require: game/...`. Алиасы из `.luaurc` понимают и `luau-lsp`, и `darklua`.
3. **`init`/`sync` создают `rokit.toml` и `pesde.toml`, если их нет:**
   без `rokit.toml` rokit-шимы `stylua`/`darklua`/`rojo`/`luau-lsp` падают с
   `Failed to find tool 'x' in any project manifest file`; pesde требует `scope/name` и
   `[target] environment`, поэтому генерируется `<name>/<name>` и среда по рантайму.
4. **`init` работает без интерактива:** `--yes`, `--name=`, `--runtime=`, `--target=`, `--editor=`.
   Это же используется в e2e-прогонах.
5. **`ci` включает `--locked` только при наличии `pesde.lock`**, иначе `pesde install`:
   на свежем проекте `--locked` падает с `lockfile is out of sync`.
6. **`check` сам генерирует `sourcemap.json`**, если его нет. Для `roblox` анализ идёт с
   `--platform=roblox --sourcemap=sourcemap.json --definitions=@roblox=.sherpa/globalTypes.d.luau`,
   для `lune`/`lute` — с `--platform=standard`.
7. **`rojo_sourcemap` в darklua-конфиге — `../sourcemap.json`**: конфиг лежит в `.sherpa/`,
   путь резолвится от конфига, а `filePaths` внутри sourcemap — от самого sourcemap в корне.
8. **`utils/jsonx` фильтрует служебные ключи.** `@std/json` в Lute 1.0.1 кладёт в каждую
   декодированную таблицу ключ типа `userdata`; без фильтра он попадает в сгенерированные
   `default.project.json`/`build.project.json` как `"userdata: 0x...": null`.

9. **`doctor` ищет плагин Rojo в двух местах:** локальные `%LOCALAPPDATA%\Roblox\Plugins\*.rbxm*`
   и кэш Creator Store `%LOCALAPPDATA%\Roblox\<userId>\InstalledPlugins\13916111004\<version>\Plugin.rbxm`.
   Раньше проверялся только первый путь, поэтому установленный из Creator Store плагин давал ложный `[WARN]`.
