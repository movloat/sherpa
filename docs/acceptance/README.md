# Приёмка в Roblox Studio

Дата: 2026-12-12. Окружение: Roblox Studio (Place1, Edit), Rojo plugin 7.7.1 (Creator Store,
asset `13916111004`), sherpa `0.1.0` (standalone `build/sherpa.exe`).

## Как воспроизвести

```powershell
$root = Join-Path $env:TEMP "sherpa-studio"
sherpa init $root --yes --name=studio-demo --runtime=roblox --target=game --editor=none
cd $root
sherpa dev          # cold start + rojo serve на 34872 + вотчер src/
```

В Studio: открыть плагин Rojo → `Connect` (`localhost:34872`) → принять патч (`Accept`).

## Что проверено

| Проверка | Результат |
| :--- | :--- |
| Плагин видит сервер | `studio-demo`, `localhost:34872`, статус «just now» |
| Патч дерева | `ReplicatedStorage.Shared.greeting`, `ServerScriptService.Server.main`, `StarterPlayerScripts.Client.main` |
| Конвертация require | в Studio лежит `require(game:GetService('ReplicatedStorage'):WaitForChild('Shared'):WaitForChild('greeting'))` — то есть Rojo отдал результат `darklua`, а не исходник |
| Live-пересборка | правка `src/shared/greeting.luau` (`Привет` → `Привет из Studio`) без перезапуска прилетела в Studio автоматически |
| Playtest | Output: `Привет из Studio, server!` и `Привет из Studio, client!` — серверный `Script` и клиентский `LocalScript` дошли до модуля |
| `sherpa doctor` | `[PASS] Rojo plugin — ...\InstalledPlugins\13916111004\...\Plugin.rbxm` |

## Скриншоты

| Файл | Что на нём |
| :--- | :--- |
| [rojo-connect.png](rojo-connect.png) | плагин до подключения: `localhost:34872`, кнопка `Connect` |
| [rojo-patch-preview.png](rojo-patch-preview.png) | предпросмотр патча для проекта `studio-demo` |
| [rojo-connected.png](rojo-connected.png) | подключено: проект `studio-demo`, `Disconnect` |

Скриншот 3D-вьюпорта через MCP выходит пустым в этом окружении (буфер кадра не композитится),
поэтому доказательства — текстовые проверки DataModel (`execute_luau`) + снимки плагина.

## Найденный по ходу дефект

`doctor` считал плагин отсутствующим: искал только `%LOCALAPPDATA%\Roblox\Plugins`, а плагин
из Creator Store лежит в `%LOCALAPPDATA%\Roblox\<userId>\InstalledPlugins\<assetId>\<version>\Plugin.rbxm`.
Исправлено: проверяются оба места (локальные `.rbxm` + кэш Creator Store по asset id Rojo).
