# Changelog

## v0.1.0 — первый рабочий прототип

Реализован по `docs/AGENT_SPEC.md` на Lute `1.0.1-nightly.20261210`.

### Команды

* `sherpa init` — мастер создания проекта (интерактивный и `--yes`-режим), скаффолдинг шаблонов,
  `pesde.toml`, `rokit.toml`, первый коммит при настроенной git identity.
* `sherpa sync` — генерация `.luaurc`, `stylua.toml`, `.sherpa/darklua.*.json`,
  `default.project.json` (только если его нет), `.sherpa/build.project.json`, `.gitignore`,
  блока `.vscode/settings.json`; скачивание `globalTypes.d.luau` для Roblox.
* `sherpa dev` — cold start, вотчер `src/` (с переподпиской на новые подпапки), `rojo serve`,
  корректное завершение по `SIGINT`/`SIGTERM`/`SIGBREAK`.
* `sherpa build [--dev]` — `darklua` в `.sherpa/dist`, для `prod` + `build.prod.output` — `rojo build`.
* `sherpa check` — `stylua --check` + `luau-lsp analyze` со сводной таблицей статусов.
* `sherpa test [-- args]` — запуск через `lune`/`lute`/`rocale`.
* `sherpa ci` — `pesde install` → `sync` → `check` → `test` → `build` (fail-fast).
* `sherpa doctor` — версии инструментов, конфиги, состояние, плагин Rojo, настройки VS Code.
* `sherpa hooks install|uninstall` — Git `pre-commit` с маркерами.
* `sherpa add|install|upgrade` — проброс в `pesde` + `sync` и `rojo sourcemap`.

### Инфраструктура

* Vendored `batteries` (toml, richterm, cli, collections/deque) — в Lute 1.0.1 они не доступны
  в рантайме; подключены через алиас `batteries` в `.luaurc`.
* Тесты `@std/test` (51 кейс), CI (Windows + Ubuntu), standalone-бинарник через `lute compile`.
