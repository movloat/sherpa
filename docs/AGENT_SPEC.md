# Техническое задание: Прототип CLI-утилиты `sherpa` (v0.1) на Lute

## 1. Цель задачи

Реализовать рабочий кроссплатформенный (Windows, macOS, Linux) прототип CLI-утилиты **`sherpa`** на языке **Luau** под рантайм **Lute** (v1.0+). Утилита должна компилироваться в единый standalone-бинарник через `lute compile` и покрывать полный цикл управления Luau/Roblox-проектом: инициализация, генерация конфигов, настройка VS Code, dev-режим (`rojo` + `darklua`), prod-сборка, проверки, тесты, CI, диагностика, Git-хуки и обертка над `pesde`.

---

## 2. Технологический стек и строгие ограничения среды Lute

1. **Язык и типизация:** Luau со строгим режимом `--!strict` в каждом `.luau` файле.
2. **Встроенные модули Lute (использовать их, не изобретать велосипеды):**
   * `@lute/fs` — работа с ФС и `fs.watch`.
   * `@lute/process` — запуск внешних утилит (`process.run`, `process.system`), переменные окружения, `process.onSignal`, `process.cwd`, `process.exit`.
   * `@lute/crypto` — хэширование `sherpa.toml` для `.sherpa/state.json`.
   * `@std/json` — сериализация/парсинг чистого JSON.
   * `@std/path` — кроссплатформенная сборка и нормализация путей.
   * `@std/net` — скачивание `globalTypes.d.luau`.
   * `@std/task` — `task.wait`, `task.spawn`, `task.defer`, `task.cancel` (для debounce и корутин).
   * `@std/io` — чтение ввода пользователя и вывод.
   * `@batteries/toml` — парсинг `sherpa.toml`.
   * `@batteries/cli` — парсинг CLI-аргументов и флагов.
   * `@batteries/richterm` — ANSI-стилизация вывода.
   * *Примечание:* перед использованием импортов проверь точные сигнатуры `@batteries/*` и `@std/*` в установленной версии Lute в текущем окружении и при расхождении адаптируй обертки в `src/utils/` и `src/tools/runner.luau`.
3. **Ограничения Lute (ОБЯЗАТЕЛЬНО учесть):**
   * **Автономность `lute compile`:** запрещено читать статические шаблоны с диска относительно бинарника. Все файлы пресетов в `src/templates/` должны быть `.luau`-модулями, возвращающими `{ [string]: string }` (карта `относительный_путь -> содержимое`).
   * **Нет raw mode терминала:** интерактивные меню в `sherpa init` реализовывать через чистые нумерованные списки (`1`, `2`, `3`) с дефолтным выбором по `Enter` — без попыток читать стрелки клавиатуры.
   * **Нет потокового stdout и `child:kill()` у дочерних процессов:** долгоживущий `rojo serve` и форвардинг `pesde` запускать через `stdio = "inherit"` (это сохраняет цвета/TTY и позволяет `Ctrl+C` нативно завершать дочерние процессы на уровне группы процессов ОС). Короткоживущие утилиты (`rojo sourcemap`, `darklua`, `stylua`, `luau-lsp`, `git`) запускать через `process.run` с перехватом `stdout`/`stderr` и `exitcode`.
   * **Кроссплатформенность (Windows + POSIX):** все пути собирать через `@std/path`, при генерации JSON/TOML-конфигов (`.luaurc`, `darklua`, `rojo`) нормализовать разделители в прямые слэши `/`. Поиск бинарников делать через `where` (Windows) / `which` (Unix) или прямым сканированием `PATH` с учетом `.exe`/`.cmd` на Windows.

---

## 3. Структура проекта

Создать репозиторий со следующей структурой и файлом `.luaurc` в корне для алиасов самой `sherpa`:

```json
{
  "aliases": {
    "commands": "./src/commands",
    "core": "./src/core",
    "generators": "./src/generators",
    "editors": "./src/editors",
    "tools": "./src/tools",
    "templates": "./src/templates",
    "utils": "./src/utils"
  }
}
```

```text
sherpa/
├── .luaurc
├── src/
│   ├── main.luau                 # Точка входа, роутинг подкоманд, перехват ошибок
│   ├── types.luau                # Все общие типы данных
│   ├── commands/
│   │   ├── init.luau
│   │   ├── sync.luau
│   │   ├── dev.luau
│   │   ├── build.luau
│   │   ├── check.luau
│   │   ├── test.luau
│   │   ├── ci.luau
│   │   ├── doctor.luau
│   │   ├── hooks.luau
│   │   └── pkg.luau              # add / install / upgrade -> pesde
│   ├── core/
│   │   ├── config.luau           # Парсинг, валидация, нормализация и дефолты sherpa.toml
│   │   ├── state.luau            # .sherpa/state.json (хэш конфига, авто-синк)
│   │   ├── context.luau          # Поиск корня проекта вверх по дереву, ProjectContext
│   │   ├── pipeline.luau         # Оркестрация sourcemap -> darklua -> rojo build
│   │   └── watcher.luau          # Обертка над fs.watch + debounce + сериализованная очередь
│   ├── generators/
│   │   ├── luaurc.luau
│   │   ├── stylua.luau
│   │   ├── rojo.luau
│   │   ├── darklua.luau
│   │   └── gitignore.luau
│   ├── editors/
│   │   ├── init.luau             # Автодетекция и роутинг по editor.type
│   │   └── vscode.luau           # Детект расширений, JSONC-патч, fileNesting
│   ├── tools/
│   │   ├── runner.luau           # Универсальная обертка над @lute/process + поиск бинарников
│   │   ├── rojo.luau
│   │   ├── darklua.luau
│   │   ├── stylua.luau
│   │   ├── luau_lsp.luau
│   │   ├── pesde.luau
│   │   └── git.luau
│   ├── templates/
│   │   ├── init.luau
│   │   ├── roblox_game.luau
│   │   ├── roblox_plugin.luau
│   │   ├── roblox_package.luau
│   │   ├── lune_general.luau
│   │   ├── lune_package.luau
│   │   └── lute_general.luau
│   └── utils/
│       ├── ui.luau               # Стилизованный вывод, префиксы, спиннер/тайминг, промпты
│       ├── fs_extra.luau         # ensureDir, cleanDir, readFileSafe, writeIfChanged
│       ├── jsonc.luau            # Стриппер комментариев + точечный патчер JSONC
│       ├── toml_writer.luau      # Сериализатор Luau-таблиц в валидный TOML
│       └── errors.luau           # Типизированные ошибки CLI с кодами возврата
└── tests/
    ├── jsonc.test.luau
    ├── toml_writer.test.luau
    ├── config.test.luau
    └── generators.test.luau
```

---

## 4. Контракты данных (`src/types.luau` и `src/core/config.luau`)

### 4.1. Типы и валидация
```luau
export type Runtime = "roblox" | "lune" | "lute"
export type Target = "game" | "plugin" | "package" | "general"
export type EditorType = "vscode" | "zed" | "neovim" | "none"
export type TestRunner = "lune" | "lute" | "rocale"
```

Правила валидации в `core/config.luau`:
* Обязательные поля: `project.name` (непустая строка), `project.runtime`.
* Валидация пар `(runtime, target)`:
  * `roblox`: допустимы `"game" | "plugin" | "package"` (дефолт: `"game"`).
  * `lune`: допустимы `"general" | "package"` (дефолт: `"general"`).
  * `lute`: поле опционально, допустимо `nil | "general" | "package"` (дефолт: `"general"`).
  * При несовместимой паре — понятная ошибка с указанием допустимых значений.
* Дефолты:
  * `project.src = "src"`
  * `editor.type = "none"`, `editor.nesting = true`
  * `build.dev.sourcemap = true`
  * `build.prod.minify = true`, `build.prod.inline_constants = true`, `build.prod.define = {}`
  * `check.strict = true`, `check.format = true`
  * `tools.rojo.port = 34872`
* Нормализация `[aliases]`: если ключ начинается с `"@"` (например, `"@shared"`), удалить ведущий `"@"` при сохранении в нормализованную структуру.

### 4.2. Контекст проекта (`src/core/context.luau`)
* `Context.findRoot(startDir?)`: поднимается вверх от `process.cwd()` до корня ФС в поисках `sherpa.toml`. Если не найден — возвращает структурированную ошибку `"sherpa.toml not found. Run 'sherpa init' to create a project."`.
* Содержит вычисленные абсолютные пути: `root`, `sherpaDir` (`<root>/.sherpa`), `distDir` (`<root>/.sherpa/dist`), `sourcemapPath` (`<root>/.sherpa/sourcemap.json`), `configPath`, `config: SherpaConfig`, `isWindows: boolean`.

### 4.3. Авто-синк (`src/core/state.luau`)
* Хранит `.sherpa/state.json` вида:
  ```json
  {
    "configHash": "<sha256_hex>",
    "sherpaVersion": "0.1.0",
    "lastSync": 1700000000
  }
  ```
* `State.ensureSynced(ctx, syncFn)`: вычисляет хэш сырого текста `sherpa.toml` (плюс факт наличия папок `roblox_packages` / `roblox_server_packages` / `luau_packages`). Если хэш отличается от сохраненного или `.sherpa/` отсутствует — вызывает `syncFn(ctx, { silent = true })`.

---

## 5. Детали реализации критических утилит

### 5.1. `src/utils/fs_extra.luau`
* `writeIfChanged(filePath: string, content: string): boolean`: читает текущий файл (если есть); если содержимое байт-в-байт совпадает — НЕ пишет на диск и возвращает `false`. Иначе создает родительские папки (`ensureDir`), пишет файл и возвращает `true`. Это предотвращает лишние переиндексации `luau-lsp` и `rojo`.
* `cleanDir(dirPath: string)`: безопасно очищает `.sherpa/dist` перед чистой сборкой, создавая папку заново.

### 5.2. `src/utils/jsonc.luau`
Должен предоставлять две чистые функции (обязательно покрыть тестами!):
1. `jsonc.parse(text: string): any`:
   * Посимвольный сканер с отслеживанием состояния `inString` и экранирования `\"`.
   * Вырезает однострочные комментарии `// ...` до `\n` и блочные `/* ... */` (вне строк).
   * Удаляет висячие запятые перед `}` и `]` (вне строк).
   * Передает очищенную строку в `@std/json`.
2. `jsonc.patchTopLevel(text: string, updates: { [string]: any }): string`:
   * Предназначен для безопасного редактирования `.vscode/settings.json` с сохранением всех пользовательских комментариев и форматирования.
   * Если файл пустой или не содержит `{}` — генерирует форматированный JSON с отступом 2 пробела.
   * Для каждого ключа `k` из `updates`:
     * Сканирует верхний уровень (глубина скобок `depth == 1`, игнорируя строки и комментарии).
     * Если ключ найден — вычисляет точный диапазон байтов `[valStart, valEnd]` его значения (поддерживая строки, числа, булевы, массивы `[...]`, объекты `{...}` с корректным подсчетом вложенности) и заменяет только этот диапазон на сериализованное значение.
     * Если ключ не найден — вставляет `"key": <serialized>` перед финальной закрывающей `}` верхнего уровня, аккуратно добавляя запятую после предыдущего непустого свойства (если ее не было).

### 5.3. `src/utils/toml_writer.luau`
* Функция `tomlWriter.encode(tbl: { [string]: any }): string`:
  * Сначала записывает скалярные ключи (`string`, `number`, `boolean`, плоские массивы примитивов), отсортированные по алфавиту для детерминированности вывода (важно для `writeIfChanged`).
  * Затем записывает вложенные таблицы как `[section]` / `[section.subsection]`.
  * Корректно экранирует строки (`\"`, `\\`, `\n`).

---

## 6. Спецификация генераторов (`src/generators/`)

Все генераторы должны быть чистыми функциями `(ctx: ProjectContext) -> string` (или таблицу файлов), чтобы их можно было тестировать без ФС.

1. **`generators/luaurc.luau` -> `.luaurc` (в корне):**
   * Читает `[aliases]` из `config`. Преобразует значения в относительные пути с `./` и прямыми слэшами (`"shared": "./src/shared"`).
   * Проверяет существование папок `pesde` в корне (`roblox_packages`, `roblox_server_packages`, `luau_packages`). Если папка существует и алиас с таким именем не переопределен вручную — добавляет его в `.luaurc` (например, `"roblox_packages": "./roblox_packages"`).
   * Добавляет `"languageMode": "strict"`, если `check.strict == true`.

2. **`generators/stylua.luau` -> `stylua.toml` (в корне):**
   * Базовые дефолты: `column_width = 120`, `line_endings = "Unix"`, `indent_type = "Tabs"`, `indent_width = 4`, `quote_style = "AutoPreferDouble"`.
   * Мерджит поверх все поля из `config.tools.stylua` (если заданы). Сериализует через `toml_writer`.

3. **`generators/rojo.luau` (только для `runtime == "roblox"`):**
   * Генерирует `default.project.json` (в корне), **только если файл еще не существует** (или передан флаг `sync --force-rojo`), чтобы не перезаписать ручное дерево DataModel разработчика. Структура зависит от `target`:
     * `game`: `DataModel` с `ReplicatedStorage.Shared -> src/shared`, `ServerScriptService.Server -> src/server`, `StarterPlayer.StarterPlayerScripts.Client -> src/client` (+ маппинг `roblox_packages` в `ReplicatedStorage.Packages`, `roblox_server_packages` в `ServerScriptService.ServerPackages`, если папки существуют).
     * `plugin` / `package`: корневой `$path` на `src`.
   * **Всегда** генерирует `.sherpa/build.project.json`: читает актуальный `default.project.json`, рекурсивно обходит JSON-дерево и заменяет все `$path`, начинающиеся с `config.project.src` (например, `"src/shared"`), на относительный путь от `.sherpa/` к `.sherpa/dist/...` (т.е. `"dist/shared"`), а остальные пути (например, `"roblox_packages"`) корректирует с префиксом `"../"` так, чтобы они корректно разрешались изнутри `.sherpa/`.

4. **`generators/darklua.luau` -> `.sherpa/darklua.dev.json` и `.sherpa/darklua.prod.json`:**
   * Общее правило для обоих профилей (для `runtime == "roblox"`):
     ```json
     {
       "rule": "convert_require",
       "current": { "name": "luau" },
       "target": {
         "name": "roblox",
         "rojo_sourcemap": ".sherpa/sourcemap.json",
         "indexing_style": "wait_for_child"
       }
     }
     ```
   * Для **`darklua.dev.json`**: только `convert_require` (и опциональные `tools.darklua.extra_rules`).
   * Для **`darklua.prod.json`**:
     * `convert_require`
     * Если задан `build.prod.define`: для каждой пары `(key, value)` добавить правило `{ "rule": "inject_global_value", "identifier": key, "value": value }`.
     * Если `build.prod.inline_constants == true`: добавить `"compute_expression"`, `"remove_unused_if_branch"`, `"remove_unused_while"`, `"filter_after_early_return"`.
     * Если `build.prod.minify == true`: добавить `"remove_comments"`, `"remove_empty_do"`, `"remove_spaces"`, `"rename_variables"`.
     * Добавить `tools.darklua.extra_rules` в конец массива правил.

5. **`generators/gitignore.luau` -> `.gitignore`:**
   * Не перезаписывает существующий файл, а дописывает недостающие строки под блоком `# sherpa`: `.sherpa/`, `build/`, `*.rbxl.lock`, `*.rbxlx.lock`.

---

## 7. Спецификация настройки VS Code (`src/editors/vscode.luau`)

1. **Автодетекция редактора (`editors/init.luau`):**
   * Проверяет наличие `.vscode/` в проекте, бинарника `code` в `PATH` или переменной окружения `VSCODE_PID` / `TERM_PROGRAM == "vscode"`.
2. **Детекция расширений VS Code:**
   * Пробует выполнить `code --list-extensions` (с кэшированием результата на время запуска). Если `code` недоступен — проверяет директорию `~/.vscode/extensions/` на наличие папок с префиксами `johnnymorganz.luau-lsp-` и `johnnymorganz.stylua-`.
3. **Патч `.vscode/settings.json` через `utils/jsonc.luau`:**
   * Формирует таблицу `updates`:
     * Если найден `luau-lsp`:
       * `["luau-lsp.sourcemap.enabled"] = true` (для `roblox`)
       * `["luau-lsp.sourcemap.rojoProjectFile"] = "default.project.json"` (для `roblox`)
       * `["luau-lsp.require.mode"] = "relativeToFile"`
       * `["luau-lsp.types.definitionFiles"] = { ".sherpa/globalTypes.d.luau" }` (для `roblox`, если файл существует или будет скачан)
     * Если найден `stylua`:
       * `["[luau]"] = { ["editor.defaultFormatter"] = "JohnnyMorganz.stylua" }`
     * Если `config.editor.nesting == true`:
       * `["explorer.fileNesting.enabled"] = true`
       * `["explorer.fileNesting.patterns"]` — **мерджить** с существующими паттернами пользователя (не затирать чужие!), добавив/обновив ключ:
         `"sherpa.toml": "pesde.toml, pesde.lock, .luaurc, stylua.toml, default.project.json"`

---

## 8. Детальная логика команд (`src/commands/`)

### 8.1. `sherpa init`
1. Проверить, нет ли уже `sherpa.toml` (если есть — спросить подтверждение или выйти с ошибкой).
2. Интерактивный ввод через `ui.select`:
   * Имя проекта (дефолт — имя текущей папки).
   * Рантайм: `1) roblox`, `2) lune`, `3) lute`.
   * Таргет (зависит от рантайма): для `roblox` (`game` / `plugin` / `package`), для `lune` (`general` / `package`), для `lute` — пропустить (ставить `general`).
   * Редактор: показать найденные редакторы + пункт `skip (none)`.
3. Создать файлы из `templates/<runtime>_<target>.luau`, записать `sherpa.toml`, минимальный `pesde.toml` (если отсутствует), обновить `.gitignore`.
4. Вызвать `commands/sync.run(ctx)`.
5. Если отсутствует `.git`: выполнить `git init`. Проверить `git config user.name` и `git config user.email`. Если оба непустые — выполнить `git add -A` и `git commit -m "chore: init project with sherpa"`. Иначе вывести warning: `"Git identity not configured; skipping initial commit."`.

### 8.2. `sherpa sync`
1. Загрузить `ctx`. Создать `.sherpa/`.
2. Запустить генераторы (`.luaurc`, `stylua.toml`, `rojo`, `darklua`, `.gitignore`) через `writeIfChanged`.
3. Для `runtime == "roblox"`: если `.sherpa/globalTypes.d.luau` отсутствует — скачать с `https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau` через `@std/net` (при ошибке сети — мягкое предупреждение, не падать).
4. Применить настройки редактора (`editors.sync(ctx)`).
5. Сохранить новый хэш в `.sherpa/state.json`.
6. Вывести краткий отчет (какие файлы обновлены, какие без изменений).

### 8.3. `sherpa add / install / upgrade` (`commands/pkg.luau`)
1. Проверить наличие `pesde` в `PATH`.
2. Пробросить все аргументы в `pesde <subcmd> <args...>` с `stdio = "inherit"`.
3. Если exit code ~= 0 — выйти с тем же кодом.
4. Post-hook: вызвать `sync` (чтобы подхватить новые `*_packages` в `.luaurc` и `build.project.json`) и, если `runtime == "roblox"`, выполнить `rojo sourcemap default.project.json -o .sherpa/sourcemap.json`.

### 8.4. `sherpa dev` + `core/watcher.luau` + `core/pipeline.luau`
Архитектура без race conditions:
1. `State.ensureSynced(ctx)`.
2. **Cold start (строго последовательно):**
   * `cleanDir(ctx.distDir)`
   * Если `runtime == "roblox"`: `rojo sourcemap default.project.json -o .sherpa/sourcemap.json`
   * `darklua process <src> .sherpa/dist -c .sherpa/darklua.dev.json`
3. **Watcher (`core/watcher.luau`):**
   * Подписаться через `fs.watch` на `ctx.config.project.src` (и рекурсивно на его подпапки, если `fs.watch` на текущей ОС не рекурсивен — обязательно проверить поведение и реализовать fallback-подписку на поддиректории при создании новых папок) + на `default.project.json` и `sherpa.toml`.
   * **Debounce + Serialized Queue:** события аккумулируются в течение `80ms` с флагами `needsResync` (если тронут `sherpa.toml`), `needsSourcemap` (если событие `rename`, добавлен/удален файл или изменен `default.project.json`), `needsDarklua` (любое изменение в `src/`).
   * Если в момент прихода нового события сборка уже идет (`isBuilding == true`), установить флаг `pendingBuild = true` и пересчитать сразу после завершения текущей, не запуская два `darklua` одновременно.
   * Печатать понятный лог с префиксом `[sherpa]` и временем пересборки в мс (например: `[sherpa] Rebuilt in 42ms`).
4. **Долгоживущий `rojo serve` (для `runtime == "roblox"`):**
   * Запускается в корутине (`task.spawn`) после успешного Cold Start: `rojo serve .sherpa/build.project.json --port <port>` с `stdio = "inherit"`.
   * Обработчик `process.onSignal("SIGINT", ...)`: закрывает все `WatchHandle:close()`, печатает `[sherpa] Shutting down...` и завершает работу.

### 8.5. `sherpa build [--dev]`
1. `State.ensureSynced(ctx)`.
2. `cleanDir(ctx.distDir)`.
3. Если `runtime == "roblox"`: сгенерировать `.sherpa/sourcemap.json`.
4. Выбрать конфиг: `.sherpa/darklua.dev.json` (при `--dev`) или `.sherpa/darklua.prod.json`.
5. Запустить `darklua process <src> .sherpa/dist -c <darkluaConfig>`.
6. Если `runtime == "roblox"` и в `build.prod.output` задан путь: убедиться, что родительская папка существует, и запустить `rojo build .sherpa/build.project.json -o <output>`.
7. Вывести итоговый путь, статус и время сборки.

### 8.6. `sherpa check`
1. `State.ensureSynced(ctx)`.
2. Для `runtime == "roblox"`: если нет `.sherpa/sourcemap.json`, сгенерировать его.
3. Шаг 1 (если `check.format == true`): запустить `stylua --check <src>`.
4. Шаг 2: запустить `luau-lsp analyze` со следующими аргументами:
   * Для `roblox`: `--sourcemap=.sherpa/sourcemap.json` и (если файл скачан) `--defs=.sherpa/globalTypes.d.luau`.
   * Общие: `--ignore="*_packages/**"`, `--ignore=".sherpa/**"`, `<src>`.
5. Запустить оба шага (не обрывать на `stylua`, чтобы пользователь увидел сразу все проблемы), вывести сводную таблицу статусов `[PASS]` / `[FAIL]` и вернуть exit code `1`, если упал хотя бы один шаг.

### 8.7. `sherpa test [-- extra args]`
1. `State.ensureSynced(ctx)`.
2. Проверить наличие секции `[test]` (`runner` и `entrypoint`). Если не задана — понятная ошибка с примером конфигурации.
3. Сформировать команду:
   * `lune`: `lune run <entrypoint> <extra...>`
   * `lute`: `lute <entrypoint> <extra...>`
   * `rocale`: `rocale-cli <entrypoint> <extra...>`
4. Запустить с `stdio = "inherit"` и вернуть exit code раннера.

### 8.8. `sherpa ci`
Выполнять строго последовательно (fail-fast на первом ненулевом коде):
1. Если существует `pesde.toml` -> `pesde install --locked`.
2. `sherpa sync`.
3. `sherpa check`.
4. Если настроена секция `[test]` -> `sherpa test`.
5. `sherpa build`.

### 8.9. `sherpa doctor`
Ничего не изменяет на диске. Проверяет и печатает статусы (`[OK]`, `[WARN]`, `[FAIL]`):
1. Наличие и версии (`--version`) бинарников в `PATH`: `git`, `pesde`, `stylua`, `luau-lsp`, `darklua`, `rojo` (если `roblox`), и выбранного test runner.
2. Наличие и валидность `sherpa.toml`, актуальность хэша в `.sherpa/state.json`.
3. Наличие `.luaurc` и `.sherpa/globalTypes.d.luau` (для `roblox`).
4. Проверка плагина Rojo в Studio (только `roblox`):
   * Windows: `%LOCALAPPDATA%\Roblox\Plugins`
   * macOS: `~/Documents/Roblox/Plugins`
   * Искать файл, содержащий `rojo` (case-insensitive) с расширением `.rbxm` / `.rbxmx`. При отсутствии выдать `[WARN]` с подсказкой.
5. Проверка `.vscode/settings.json` на синтаксическую валидность (через `jsonc.parse`) и наличие конфликтующих ключей.

### 8.10. `sherpa hooks <install|uninstall>`
1. Определить путь к хукам через `git rev-parse --git-path hooks`. Если не git-репозиторий — ошибка.
2. Работать с файлом `<hooksDir>/pre-commit`.
3. Использовать блок с маркерами:
   ```sh
   # >>> sherpa hook >>>
   sherpa check || exit 1
   # <<< sherpa hook <<<
   ```
4. `install`: если файл не существует — создать с `#!/bin/sh` и блоком; если существует — заменить существующий блок маркеров либо дописать в конец. На Unix выполнить `chmod +x <hookPath>`.
5. `uninstall`: удалить блок между маркерами (и сам файл, если кроме `#!/bin/sh` и пустых строк ничего не осталось).

---

## 9. Порядок реализации для ИИ-агента

Выполняй реализацию поэтапно, проверяя работоспособность каждого этапа перед переходом к следующему:

1. **Этап 1 (Инфраструктура и утилиты):** `src/types.luau`, `src/utils/{errors,ui,fs_extra,toml_writer,jsonc}.luau`, `src/tools/runner.luau`. Написать и прогнать `tests/jsonc.test.luau` и `tests/toml_writer.test.luau`.
2. **Этап 2 (Конфиг, состояние и генераторы):** `src/core/{config,context,state}.luau`, `src/generators/*`, `src/editors/{init,vscode}.luau`. Написать и прогнать `tests/config.test.luau` и `tests/generators.test.luau`.
3. **Этап 3 (Базовые команды и шаблоны):** `src/templates/*`, `src/tools/git.luau`, `src/commands/{sync,init,doctor,hooks}.luau`, `src/main.luau`. Проверить `sherpa init` и `sherpa sync` на тестовой временной папке.
4. **Этап 4 (Пайплайн и dev/build):** `src/tools/{rojo,darklua,stylua,luau_lsp,pesde}.luau`, `src/core/{pipeline,watcher}.luau`, `src/commands/{build,dev,check,test,ci,pkg}.luau`.
5. **Этап 5 (Сборка и верификация):** собрать standalone-бинарник через `lute compile src/main.luau` и прогнать end-to-end сценарий на сгенерированном Roblox-проекте.

---

## 10. Критерии приемки (Acceptance Criteria)

- [ ] Весь код в `src/` проходит строгую проверку типов без ошибок (`--!strict`).
- [ ] Все юнит-тесты в `tests/` проходят успешно:
  * `jsonc.patchTopLevel` сохраняет однострочные (`//`) и блочные (`/* */`) комментарии, корректно обновляет существующий ключ и добавляет новый без поломки JSON.
  * Генератор `rojo` корректно переписывает `$path` из `default.project.json` в `.sherpa/build.project.json`.
  * Генератор `luaurc` убирает ведущий `@` у алиасов и подхватывает `roblox_packages`.
- [ ] `sherpa init` создает готовый проект, корректно обрабатывает отсутствие `git user.name` и настраивает `fileNesting` в `.vscode/settings.json`.
- [ ] Повторный запуск `sherpa sync` без изменений в `sherpa.toml` не перезаписывает файлы на диске (`writeIfChanged` возвращает `false`).
- [ ] `sherpa dev` пересобирает `.sherpa/dist` при сохранении файла в `src/`, запускает `rojo sourcemap` только при структурных изменениях и не допускает параллельных гонок `darklua`.
- [ ] `lute compile` успешно собирает проект в автономный исполняемый файл без внешних зависимостей от папки `src/templates/`.