# Roblox Studio acceptance

Date: 2026-12-12. Environment: Roblox Studio (Place1, Edit), Rojo plugin 7.7.1 (Creator Store,
asset `13916111004`), sherpa `0.1.0` (standalone `build/sherpa`).

## How to reproduce

```powershell
$root = Join-Path $env:TEMP "sherpa-studio"
sherpa init $root --yes --name=studio-demo --runtime=roblox --target=game --editor=none
cd $root
sherpa dev          # cold start + rojo serve on 34872 + src/ watcher
```

In Studio: open the Rojo plugin → `Connect` (`localhost:34872`) → accept the patch (`Accept`).

## Verified

| Check | Result |
| :--- | :--- |
| Plugin sees the server | `studio-demo`, `localhost:34872`, status "just now" |
| Tree patch | `ReplicatedStorage.Shared.greeting`, `ServerScriptService.Server.main`, `StarterPlayerScripts.Client.main` |
| Require conversion | Studio holds `require(game:GetService('ReplicatedStorage'):WaitForChild('Shared'):WaitForChild('greeting'))` — Rojo serves the `darklua` output, not the source |
| Live rebuild | editing `src/shared/greeting.luau` (`Привет` → `Привет из Studio`) reached Studio without reconnecting |
| Playtest | Output: `Привет из Studio, server!` and `Привет из Studio, client!` — the server `Script` and client `LocalScript` both resolved the module |
| `sherpa doctor` | `[PASS] Rojo plugin — ...\InstalledPlugins\13916111004\...\Plugin.rbxm` |

## Screenshots

| File | Content |
| :--- | :--- |
| [rojo-connect.png](rojo-connect.png) | plugin before connecting: `localhost:34872`, `Connect` button |
| [rojo-patch-preview.png](rojo-patch-preview.png) | patch preview for the `studio-demo` project |
| [rojo-connected.png](rojo-connected.png) | connected: project `studio-demo`, `Disconnect` |

A 3D viewport screenshot through MCP comes out blank in this environment (the frame buffer is not
composited), so the evidence is the textual DataModel checks (`execute_luau`) plus plugin captures.

## Defect found along the way

`doctor` reported the plugin as missing: it only looked in `%LOCALAPPDATA%\Roblox\Plugins`, while a
Creator Store plugin lives in
`%LOCALAPPDATA%\Roblox\<userId>\InstalledPlugins\<assetId>\<version>\Plugin.rbxm`.
Fixed: both locations are checked (local `.rbxm` files and the Creator Store cache by Rojo's asset id).
