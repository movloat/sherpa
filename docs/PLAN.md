# Sherpa — план подготовки к работе (v0.1)

Дата обследования: 2026-12-12. Статус: **v0.1 реализован и проверен** — код, тесты, CI и standalone-бинарник на месте; открытыми остаются приёмка в Roblox Studio и публикация релиза.

> Перепроверено на обновлённом рантайме **Lute `1.0.1-nightly.20261210`** (замер 2026-12-12 02:04). Предыдущая ревизия плана делалась на Lute `1.0.0`; всё, что изменилось после обновления, помечено «↑ 1.0.1».

## Статус этапов

| Этап | Статус | Что сделано |
| :--- | :--- | :--- |
| P0 гигиена | ✅ | `.gitignore` пересобран, `.luaurc` с алиасами, vendor `batteries` + `NOTICE`, tests-каркас, README/CHANGELOG, CI (Windows + Ubuntu), `.styluaignore` |
| P1 утилиты | ✅ | `types`, `errors`, `ui`, `fs_extra`, `jsonx`, `jsonc`, `toml_writer`, `args`, `tools/runner` + тесты |
| P2 конфиг/генераторы | ✅ | `core/{config,context,state}`, генераторы `luaurc/stylua/rojo/darklua/gitignore/rokit/pesde`, `editors/{editors,vscode}` + тесты |
| P3 шаблоны и команды | ✅ | 6 шаблонов, `tools/git`, `commands/{create,sync,doctor,hooks}`, `main.luau` с роутингом |
| P4 пайплайн | ✅ | `tools/{rojo,darklua,stylua,luau_lsp,pesde}`, `core/{pipeline,watcher}`, `commands/{build,dev,check,test,ci,pkg}` |
| P5 сборка | ✅ | `lute compile` → `build/sherpa.exe` (8.5 МБ), e2e: `init` → `build` → `check` → `test` → `ci` → `dev` с вотчером |
| Приёмка в Studio | ✅ | Rojo 7.7.1 (Creator Store) подключился к `sherpa dev`, патч принят, дерево `ReplicatedStorage.Shared` / `ServerScriptService.Server` / `StarterPlayerScripts.Client` создано, правка `greeting.luau` прилетела live, playtest напечатал `Привет из Studio, server!` и `... client!`. Скриншоты — [docs/acceptance](acceptance) |
| Релиз | ⏳ | Q5: публикация бинарников — отдельной задачей |

Технические отклонения от ТЗ, найденные в ходе реализации, зафиксированы в
[docs/DECISIONS.md](DECISIONS.md) (раздел «Реализация v0.1»). Ключевые: переименование
`init.luau`-модулей, alias-require в шаблонах, генерация `rokit.toml`/`pesde.toml`,
`--locked` только при наличии lockfile.


---

## 1. Что есть в проекте сейчас

| Артефакт | Состояние |
| :--- | :--- |
| `docs/CONCEPT.md` | Концепт CLI-оркестратора, 104 строки, полный |
| `docs/AGENT_SPEC.md` | ТЗ на прототип v0.1, 378 строк: структура, контракты, 5 этапов, критерии приёмки |
| `AGENTS.md` | Правила: скиллы → Firecrawl → `lute` (линт) → `stylua` → `darklua` → Rojo |
| `rokit.toml` | Закреплён тулчейн (в `.gitignore`, см. §4.1). ↑ 1.0.1: `lute` запинен на **nightly** `luau-lang/lute@1.0.1-nightly.20261210` |
| `.luaurc` | Только `languageMode: strict` — **без алиасов**, которые требует ТЗ (§3) |
| `stylua.toml` | Luau, tabs, 120, LF, AutoPreferDouble — соответствует ТЗ §6.2 |
| `.gitattributes` | `* text=auto eol=lf` — согласовано с `stylua line_endings = "Unix"` |
| `.vscode/settings.json` | Ссылается на несуществующий `sharptypes.d.luau`, типов Lute нет |
| `.env` | `FIRECRAWL_API_KEY`, `ROBLOX_API_KEY`, `DEEPSEEK_API_KEY` — заполнены |
| `.agents/skills/luau-modern` | Установлен, загружен (правила современного Luau в работе) |
| `src/` | **пусто (0 файлов)** — по ТЗ должно быть ~42 файла |
| `tests/` | **отсутствует** — по ТЗ 4 теста |
| `dist/` | пусто, и **не в `.gitignore`** |
| Git | 1 коммит (`Initial commit`), ветка `main`, remote нет, identity настроена |

Итог: готовы **только документы**. Всё остальное — предмет реализации этапов 1–5 ТЗ.

---

## 2. Проверка окружения (факты, а не предположения)

Тулчейн стоит и совпадает с `rokit.toml`: `rokit 1.2.0`, `lute 1.0.1` (nightly `20261210`; `lute --version` печатает просто `1.0.1`), `stylua 2.6.0`, `darklua 0.19.0`, `luau-lsp 1.70.1`, `rojo 7.7.1`, плюс `pesde 0.7.6`, `git`, `node`. `pnpm` отсутствует (не нужен). Последний **стабильный** релиз Lute — по-прежнему `v1.0.0` (апрель 2026); `1.0.1` существует только как nightly.

Что проверено запуском (всё — уже на `1.0.1-nightly.20261210`):

| Проверка | Результат |
| :--- | :--- |
| `lute compile entry.luau` | ✅ единый exe 8.5 МБ, `@std/*`/`@lute/*` вкомпилированы, бинарник работает |
| `lute check <dir>` | ✅ рекурсивно, `--!strict` (W0), резолвит алиасы из `.luaurc`, exit 1 при ошибке |
| `lute lint <dir>` | ✅ работает, поддерживает `--rules <path>`; на чистом коде exit 0 |
| `lute format --check` | ⚠️ ↑ 1.0.1 появилась экспериментальная команда. Отступы **не** нормализует (файл с 4 пробелами оставила как есть), при `--check` ругается даже на файлы, которые при форматировании не меняет |
| `lute setup` | ✅ ↑ 1.0.1 кладёт typedefs в `~/.lute/typedefs/1.0.1` (старая папка `1.0.0` остаётся на диске); `--with-luaurc` пишет `std`/`lute` (тильда) и **новые** `lint`/`transform` → `@std/commands/*/types` |
| `process.onSignal` | ✅ ↑ 1.0.1 появился: `process.onSignal(signal, cb): SignalHandle` (`:close()`), гарантированы `SIGINT`/`SIGTERM`, есть `SIGBREAK` (важно для Windows). Плюс `process.pid()`. В скомпилированном exe тоже работает |
| `@lute/syntax`, `@lute/debugger`, `@std/commands/*/types` | ⚠️ ↑ 1.0.1 появились typedefs. `@lute/debugger` и `@std/commands/*/types` грузятся, а `require("@lute/syntax")` → `no module present at resolved path` (экспортируется только в контексте `lute transform`) |
| `rojo sourcemap` | ✅ |
| `darklua process` + `convert_require` (roblox) | ✅ **только** при sourcemap в корне проекта (см. §3.5) |
| `luau-lsp analyze` | ⚠️ по умолчанию `--platform=roblox`; для lute/lune нужен `--platform=standard`. Тильда `~` в алиасах резолвится. Рабочий вызов: `luau-lsp analyze --platform=standard --ignore="**/.lute/**" src` → только реальные ошибки проекта |
| `stylua --check` | ✅ работает, на неформатированном коде exit 1 |
| `fs.watch` на Windows | ⚠️ **по-прежнему не рекурсивен**: события только для самой папки; создание `sub/b.luau` не замечено (проверено дважды — на 1.0.0 и 1.0.1) |
| Долгоживущий watcher | ⚠️ держит event loop: без `process.exit(0)` процесс не завершается. ↑ 1.0.1: это можно закрывать корректно через `onSignal` + `handle:close()` |
| `fs.mkdir` | ⚠️ бросает ошибку, если папка существует (нужен `ensureDir` на `fs.exists`) |
| `@batteries/*` | ❌ ↑ 1.0.1 всё ещё отсутствуют в рантайме (`@batteries is not a valid alias`), хотя typedefs ссылаются на `../../../batteries` |
| Roblox Studio MCP | ❌ подключённых Studio нет (`studios: []`) → приёмка «в Studio» пока невозможна |
| Firecrawl MCP `firecrawl_search` | ❌ падает (`Structured content does not match the tool's output schema`); `web_search` / `web_fetch` / `firecrawl_developer_search` работают |

Вывод по окружению: **для реализации всё есть**, апдейт Lute закрыл главный дефект (`process.onSignal`). Осталось не API, а код, тесты, конфиги и `@batteries` (см. §3).

---

## 3. Расхождения ТЗ с реальностью Lute 1.0.1 (правки до кодирования)

Это самая важная часть: часть ТЗ в текущем виде нереализуема «как написано». После апдейта Lute закрылся пункт 3.3, остальные в силе (+ три новых наблюдения по 1.0.1).

| # | ТЗ говорит | Реальность | Решение |
| :--- | :--- | :--- | :--- |
| 3.1 | Использовать `@batteries/toml`, `@batteries/cli`, `@batteries/richterm` | ❌ В Lute `1.0.0` **и** `1.0.1-nightly.20261210` их нет в рантайме: `require("@batteries/toml")` → `@batteries is not a valid alias`. В typedefs лежит висячий алиас на `../../../batteries` (нужен исходник Lute) | **Vendor**: `batteries/{toml,cli,richterm}.luau` из репозитория Lute (MIT, standalone Luau без зависимостей от `lute`; toml ≈ 36 КБ, cli ≈ 10 КБ, richterm ≈ 3 КБ) в `src/vendor/batteries/` + `NOTICE`. Апгрейд Lute этот пункт **не** закрывает; свой TOML-парсер — дни работы и баги |
| 3.2 | `@std/json`: `parse` / `encode` | API: `json.deserialize` / `json.serialize` / `object` / `asObject` / `asArray` | Использовать реальные имена; в `utils/json` сделать тонкую обёртку, чтобы не размазывать по коду |
| 3.3 | `process.onSignal("SIGINT", ...)` в `sherpa dev` (ТЗ §8.4) | ✅ **↑ 1.0.1: решено.** `process.onSignal(signal, cb)` есть, гарантированы `SIGINT`/`SIGTERM`, на Windows есть `SIGBREAK` | Реализовать как в ТЗ: на сигнал закрыть все `WatchHandle`, напечатать `[sherpa] Shutting down...`, `process.exit(0)`; `rojo serve` — `stdio = "inherit"` (Ctrl+C гасит группу процессов ОС). Осталось проверить доставку `SIGINT` в скомпилированном exe (спайк в P4) |
| 3.4 | `task.cancel` из `@std/task` | В `@lute/task` его нет, в `@std/task` — есть | Импортировать `@std/task` для debounce/cancel, `@lute/task` — для `wait`/`spawn` |
| 3.5 | `.sherpa/sourcemap.json` как `rojo_sourcemap` для darklua (ТЗ §6.4) | darklua резолвит `filePaths` sourcemap **относительно директории самого sourcemap**, поэтому из `.sherpa/` конвертация молча ломается: `WARN unable to find source path` + `require` остаётся путевым | Генерировать `sourcemap.json` **в корне проекта** (и в `.gitignore`), в конфиге darklua — `"rojo_sourcemap": "sourcemap.json"`. Проверено: конвертация в `game:GetService(...):WaitForChild(...)` работает |
| 3.6 | `luau-lsp analyze --defs=<path>` (ТЗ §8.6) | Флаги: `--definitions @NAME=PATH`, `--sourcemap`, `--base-luaurc`, `--ignore`, `--platform`, `--settings`; по умолчанию `--platform=roblox` | Для `lute`/`lune`: `--platform=standard`, для `roblox`: `--sourcemap=<root>/sourcemap.json` + `--definitions=@roblox=<globalTypes.d.luau>`; всегда `--ignore="**/*_packages/**"`, `--ignore="**/.lute/**"` |
| 3.7 | `luau-lsp.types.definitionFiles = { ".sherpa/globalTypes.d.luau" }` (ТЗ §7) | В настройках VS Code это массив (в репо — объект `{"@sharp": ...}`) | `["..."]`, плюс отдельная запись для typedefs Lute |
| 3.8 | `sherpa test` гоняет `lune`/`lute`/`rocale` по `entrypoint` | Команды `lute test` нет (↑ 1.0.1 добавил `format`, `debug serve`, `self`, но не `test`); тест-библиотека есть — `@std/test` (`test.suite`, `test.case`, `runner.runRegisteredTests`, `reporter.simple`) | `tests/run.luau` — единый вход: `lute run tests/run.luau`; в `sherpa test` для раннера `lute` вызывать именно его |
| 3.9 | `stylua` как единственный форматтер | ↑ 1.0.1 появился `lute format --check` (экспериментальный). Отступы не нормализует (`stylua.toml` = табы, файл с пробелами остался с пробелами), `--check` ругается на файлы, которые сам не меняет | **Формат — только `stylua`** (правило `AGENTS.md`). `lute format` не подключать ни в CI, ни в `sherpa check` до стабилизации |
| 3.10 | `@lute/syntax` как основа для `v0.3` (лечение типов пакетов) | ↑ 1.0.1: typedefs есть (`lute/syntax/{cst,mutablecst,parser}`), но `require("@lute/syntax")` в обычном скрипте падает (`no module present at resolved path`) — модуль доступен только внутри `lute transform` | Для v0.1 не нужен. Зафиксировать в `CONCEPT.md` как зависимость v0.3 и проверить к тому моменту |
| 3.11 | Один стабильный Lute-рантайм | Стабильный релиз — `v1.0.0`, а нужный `onSignal` есть только в nightly; `lute setup` пишет typedefs в `~/.lute/typedefs/1.0.1` **без** nightly-суффикса, а старая папка `1.0.0` остаётся → риск подхватить устаревшие типы | Пин на конкретный nightly в `rokit.toml` + запись причины в `docs/DECISIONS.md`; в bootstrap/CI — `lute setup` после `rokit install` и удаление устаревших `~/.lute/typedefs/*` |

Дополнительно: `fs.watch` нерекурсивен на Windows → нужен fallback-обход подпапок и переподписка при создании новых папок (ТЗ §8.4 это предполагает — подтверждено на обеих версиях Lute); `fs.mkdir` бросает на существующей папке → в `fs_extra.ensureDir` сначала `fs.exists`; `fs.move` (↑ 1.0.1) пригодится для атомарной записи вместо read+write.

---

## 4. План подготовки

### 4.1. P0 — гигиена репозитория (до первой строки кода)

| Задача | Детали |
| :--- | :--- |
| Пересобрать `.gitignore` | Сейчас в игноре **`rokit.toml`, `.luaurc`, `stylua.toml`, `.vscode/`, `.agents/`** — то есть всё, что определяет сборку. Свежий клон не соберётся. Предлагаю: трекать `rokit.toml`, `.luaurc`, `stylua.toml`; `.vscode/` и `.agents/` оставить локальными. Добавить `dist/`, `.tmp/`, `sourcemap.json`, `*.exe`, `.sherpa/`, `build/` |
| Алиасы в `.luaurc` | `commands, core, generators, editors, tools, templates, utils` (+ `vendor`) — как в ТЗ §3. `std`/`lute`/`lint` из `lute setup --with-luaurc` **не** трекать (машинно-зависимые пути) |
| Пин Lute и typedefs | ↑ 1.0.1: в `rokit.toml` запинена **nightly** `1.0.1-nightly.20261210`; зафиксировать причину (нужен `process.onSignal`) в `docs/DECISIONS.md`. В `bootstrap`/CI: `rokit install` → `lute setup` → удалить устаревшие `~/.lute/typedefs/1.0.0` |
| Vendor batteries | `src/vendor/batteries/{toml,cli,richterm}.luau` + `LICENSE`/`NOTICE` (MIT, luau-lang/lute) + запись версии-снимка |
| Tests-каркас | `tests/run.luau` (регистрация и запуск через `@std/test`), `tests/*.test.luau` по ТЗ §3 |
| CI | `.github/workflows/ci.yml`: matrix `windows-latest`/`ubuntu-latest`: `rokit install` → `lute check src tests` → `stylua --check` → `lute lint` → `lute run tests/run.luau` → `lute compile` |
| README / LICENSE / CHANGELOG | Пока нет ни одного. README: что это, установка, `sherpa init`, структура |
| Bootstrap-скрипт | `scripts/bootstrap.ps1` / `scripts/bootstrap.sh`: `rokit install`, `lute setup`, проверка `pesde` |
| `.vscode/settings.json` | Убрать мёртвый `sharptypes.d.luau`, добавить typedefs Lute и `[luau]` formatter |
| Решения (см. §6) | Зафиксировать в `docs/DECISIONS.md` |

**Гейт P0:** `git clone` в чистую папку → `rokit install` → `lute run tests/run.luau` даёт «0 тестов, 0 падений»; `stylua --check .` и `lute lint src` чистые.

### 4.2. P1 — инфраструктура и утилиты (ТЗ этап 1)

`src/types.luau`, `src/utils/{errors,ui,fs_extra,toml_writer,jsonc}.luau`, `src/tools/runner.luau`
+ `utils/json.luau` (обёртка над `deserialize/serialize`), `utils/args.luau` (тонкий слой над vendored `cli`), `utils/ansi.luau` (обёртка над `richterm`).
Тесты: `tests/jsonc.test.luau`, `tests/toml_writer.test.luau`, `tests/toml_parser.test.luau` (vendored toml на наших кейсах `sherpa.toml`), `tests/args.test.luau`.

**Гейт P1:** `lute run tests/run.luau` — зелёный; `lute check src tests` без ошибок; `stylua --check` чистый.

### 4.3. P2 — конфиг, состояние, генераторы, редакторы (ТЗ этап 2)

`src/core/{config,context,state}.luau`, `src/generators/{luaurc,stylua,rojo,darklua,gitignore}.luau`, `src/editors/{init,vscode}.luau`.
Правки против ТЗ: sourcemap в корне (§3.5), `luau-lsp`-настройки как массив (§3.7).
Тесты: `tests/config.test.luau` (валидация пар runtime/target, нормализация `@`-алиасов), `tests/generators.test.luau` (переписывание `$path` в `build.project.json`, подхват `*_packages`, идемпотентность `writeIfChanged`).
Dogfood-пилот: сгенерировать конфиги для самого `sherpa` и прогнать `stylua --check`/`lute check`.

**Гейт P2:** два прогона генераторов подряд → второй возвращает «без изменений» (все `writeIfChanged == false`).

### 4.4. P3 — шаблоны, базовые команды, роутинг (ТЗ этап 3)

`src/templates/*` (7 шт. как `.luau`-модули, ничего не читать с диска), `src/tools/git.luau`, `src/commands/{sync,init,doctor,hooks}.luau`, `src/main.luau` (`process.args` → роутинг, единый перехват ошибок, **всегда явный `process.exit`** — иначе висит, проверено).
Смоук на временной папке: `init` → `sync` → повторный `sync` → `doctor`.

**Гейт P3:** `init` в пустой папке создаёт валидный проект; отсутствие `git user.name` даёт warning, а не падение; `sync` идемпотентен.

### 4.5. P4 — пайплайн, dev/build/check/test/ci/pkg (ТЗ этап 4)

`src/tools/{rojo,darklua,stylua,luau_lsp,pesde}.luau`, `src/core/{pipeline,watcher}.luau`, `src/commands/{build,dev,check,test,ci,pkg}.luau`.
Обязательные по фактам из §2–3 решения:
* watcher: непременная подписка на подпапки + переподписка на новые; debounce 80 мс; сериализованная очередь (`isBuilding` / `pendingBuild`);
* `rojo serve` — `stdio = "inherit"`, запуск после cold start; выход по `process.onSignal("SIGINT"\|"SIGTERM"\|\"SIGBREAK\", ...)` → закрыть вотчеры, `[sherpa] Shutting down...`, `process.exit(0)` (спайк: доставка сигнала в скомпилированный exe);
* `check`: `stylua --check` + `luau-lsp analyze` в правильном режиме платформы, оба шага выполняются, exit 1 при любом падении; `lute format` не использовать (§3.9);
* `test`: `lute run tests/run.luau` (а не несуществующий `lute test`).

**Гейт P4:** на эталонном Roblox-проекте `build --dev` и `build` дают артефакты; правка файла в `src/` пересобирает `dist` без гонок; `check` ловит и формат, и типы.

### 4.6. P5 — сборка и приёмка (ТЗ этап 5)

`lute compile src/main.luau --output build/sherpa[.exe]`; e2e-сценарий на сгенерированном проекте; прогон критериев приёмки ТЗ §10.
Для пункта «Rojo-плагин и Studio» нужно **открыть Roblox Studio** (сейчас MCP видит 0 инстансов) — иначе автоматическая проверка стыковки ограничится `rojo build` без Studio.

**Гейт P5:** бинарник запускается на чистой машине без `src/templates/` рядом → значит шаблоны действительно внутри.

Ориентир по трудозатратам (одна сессия, без параллелизации): P0 ≈ 0.5 дн, P1 ≈ 1.5, P2 ≈ 2, P3 ≈ 2, P4 ≈ 2.5 (↑ 1.0.1: `onSignal` снял обходной путь для выхода из `dev`), P5 ≈ 1.5 → **~10 дней**. Если нужно быстрее — резать по вертикали: `init`+`sync` (MVP-минимум) раньше `dev`/`ci`.

---

## 5. Что нужно подтянуть (чеклист недостающего)

**Код и конфиги**
- [ ] `src/` — 42 файла по структуре ТЗ §3 (сейчас 0)
- [ ] `src/vendor/batteries/{toml,cli,richterm}.luau` + `NOTICE` (в Lute 1.0.1 их всё ещё нет)
- [ ] алиасы в `.luaurc` (`commands`, `core`, `generators`, `editors`, `tools`, `templates`, `utils`, `vendor`)
- [ ] `tests/` + `tests/run.luau` (в Lute нет команды `test`)
- [ ] `.gitignore`: добавить `dist/`, `build/`, `.tmp/`, `sourcemap.json`, `*.exe`; **вынести из игнора** `rokit.toml`, `.luaurc`, `stylua.toml`
- [ ] `.vscode/settings.json`: убрать `sharptypes.d.luau`, добавить typedefs Lute
- [ ] `.styluaignore` (если vendor-код не должен форматироваться нашим стилем)

**Инфраструктура**
- [ ] `.github/workflows/ci.yml` (Windows + Linux): `rokit install` → `lute setup` → `lute check` → `stylua --check` → `lute lint` → тесты → `lute compile`
- [ ] `scripts/bootstrap.ps1` / `bootstrap.sh` (`rokit install`, `lute setup`, чистка устаревших `~/.lute/typedefs/*`, проверка `pesde`)
- [ ] `README.md`, `LICENSE`, `CHANGELOG.md`, `docs/DECISIONS.md` (в т.ч. «почему nightly Lute»)
- [ ] эталонный fixture-проект для e2e (`tests/fixtures/roblox-game/`)

**Внешнее (не код)**
- [ ] Roblox Studio с плагином Rojo — открыть для приёмки P5 (сейчас не подключён)
- [ ] Firecrawl MCP: `firecrawl_search` сломан — до починки использовать `web_search`/`web_fetch` (правило AGENTS.md «поиск через Firecrawl» выполнено через `firecrawl_developer_search`)
- [ ] решение по `pesde`-зависимостям `sherpa` (сейчас не нужны: только встроенные модули + vendor)

---

## 6. Решения, которые нужно принять до старта

| # | Вопрос | Рекомендация |
| :--- | :--- | :--- |
| Q1 | Трекать `rokit.toml`, `.luaurc`, `stylua.toml`? | **Да.** Без них клон невоспроизводим. `.vscode/`, `.agents/`, `.env` — локально |
| Q2 | Как закрыть `@batteries/*`? | **Vendor из Lute (MIT)**: TOML-парсер писать самому — дни работы и баги; апгрейд Lute не гарантирует наличие |
| Q3 | Нужен ли `sherpa.toml` в самом репозитории `sherpa` (dogfooding)? | **Нет до v0.2.** Инструмент не является управляемым проектом; добавим как интеграционный тест на fixtures |
| Q4 | Нужна ли приёмка «в Studio» для v0.1? | Если да — держать Studio открытым; иначе заменить на `rojo build` + ручную проверку `.rbxl` |
| Q5 | Публиковать бинарники в Releases через CI? | Позже, отдельной задачей после P5 |
| Q6 | Какой Lute держать в пине? | **Nightly `1.0.1-nightly.20261210`** — единственный способ получить `process.onSignal`; перейти на stable `1.0.1` сразу после релиза и прогнать матрицу |

---

## 7. Риски

| ID | Риск | Митигация |
| :--- | :--- | :--- |
| R1 | Lute нестабилен: рабочий `onSignal` есть только в nightly, `@batteries` нет, `fs.watch` нерекурсивен | Пин конкретного nightly + smoke-тесты на все три пункта в CI; при выходе стабильного `1.0.1`/`1.1` — обновить пин и прогнать матрицу. Вендор batteries убирает зависимость от релиза |
| R2 | `darklua` + sourcemap ведёт себя по-разному при смене версии/ОС | Зафиксировать версию 0.19.0 в `rokit.toml`, e2e-тест на конвертацию require в CI |
| R3 | Висящий процесс (watcher держит loop, ошибка до `exit`) | Правило: `main.luau` всегда завершает `process.exit`; `pipeline`/`watcher` — `xpcall` + cleanup; `onSignal` для Ctrl+C; smoke-тест «процесс завершается за N секунд» |
| R4 | ANSI-цвета в старых консолях Windows | `richterm` умеет `nocolor`; флаг `--no-color` + `NO_COLOR` |
| R5 | ТЗ местами расходится с движком (10 пунктов §3) | Правки §3 внести в `docs/AGENT_SPEC.md` **до** кодирования, иначе агенты будут писать против несуществующих API |
| R6 | Nightly-версия может быть удалена/перезаписана в релизах, `lute --version` не показывает nightly-суффикс | Дублировать точный пин в `docs/DECISIONS.md`, кэшить бинарник в CI; после `1.0.1` stable — перейти на него |
| R7 | `lute format` выглядит как замена stylua, но экспериментален и конфликтует с `stylua.toml` | Явно запретить в `AGENTS.md`/CI; единственный форматтер — stylua |

---

## 8. Порядок действий на ближайшую сессию

1. Принять решения §6 (5 вопросов).
2. Зафиксировать тулчейн: причина пина nightly-Lute в `docs/DECISIONS.md`, `lute setup`, чистка `~/.lute/typedefs/1.0.0`.
3. P0: `.gitignore`, `.luaurc`, vendor batteries, `tests/run.luau`, README/LICENSE, CI.
4. Внести правки §3 в `docs/AGENT_SPEC.md` (одна правка на пункт, чтобы спека снова была источником истины). После апдейта Lute пункт 3.3 меняется с «принять ограничение» на «реализовать `onSignal` как в ТЗ».
5. P1: `types` + `utils` + `tools/runner` + тесты → гейт P1.
6. Дальше — по этапам P2…P5, не переходя гейт без зелёных проверок: `lute check` → `lute lint` → `stylua --check` → `lute run tests/run.luau`.
