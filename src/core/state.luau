--!strict
-- Состояние проекта: `.sherpa/state.json` и хэш `sherpa.toml`.

local crypto = require("@lute/crypto")
local fs = require("@std/fs")
local path = require("@std/path")

local context = require("@core/context")
local fsExtra = require("@utils/fs_extra")
local jsonx = require("@utils/jsonx")
local types = require("@src/types")
local version = require("@src/version")

local State = {}

local PACKAGE_DIRS: { string } = { "roblox_packages", "roblox_server_packages", "luau_packages" }

--- Буфер → hex-строка.
local function toHex(value: buffer): string
	local parts: { string } = {}
	for index = 0, buffer.len(value) - 1 do
		table.insert(parts, string.format("%02x", buffer.readu8(value, index)))
	end
	return table.concat(parts)
end

--- SHA-256 в hex.
function State.hash(text: string): string
	return toHex(crypto.digest(crypto.hash.sha256, text))
end

--- Прочитать состояние, если оно есть и валидно.
function State.read(ctx: types.ProjectContext): types.StateData?
	local raw = fsExtra.readFile(ctx.statePath)
	if raw == nil then
		return nil
	end

	local ok, decoded = pcall(jsonx.decode, raw :: string)
	if not ok or typeof(decoded) ~= "table" then
		return nil
	end

	local candidate = decoded :: { [string]: any }
	if type(candidate.configHash) ~= "string" then
		return nil
	end

	return {
		configHash = candidate.configHash :: string,
		sherpaVersion = if type(candidate.sherpaVersion) == "string" then candidate.sherpaVersion :: string else "",
		lastSync = if type(candidate.lastSync) == "number" then candidate.lastSync :: number else 0,
	}
end

--- Записать состояние.
function State.write(ctx: types.ProjectContext, data: types.StateData)
	fsExtra.ensureDir(ctx.sherpaDir)
	fsExtra.writeFile(ctx.statePath, jsonx.encodePretty(data :: any) .. "\n")
end

--- Хэш текущего состояния проекта: текст конфига + наличие директорий пакетов.
function State.currentHash(ctx: types.ProjectContext): string
	local configText = fsExtra.readFile(ctx.configPath) or ""
	local parts: { string } = { configText }

	for _, directory in PACKAGE_DIRS do
		local candidate = path.format(path.join(ctx.root, directory))
		table.insert(parts, `{directory}:{if fs.exists(candidate) then "1" else "0"}`)
	end

	return State.hash(table.concat(parts, "\n"))
end

--- Нужна ли синхронизация (нет состояния, другой хэш или нет `.sherpa`).
function State.needsSync(ctx: types.ProjectContext): boolean
	if not fsExtra.isDir(ctx.sherpaDir) then
		return true
	end

	local stored = State.read(ctx)
	if stored == nil then
		return true
	end

	return stored.configHash ~= State.currentHash(ctx)
end

--- Гарантировать актуальность конфигов: при необходимости вызвать `syncFn` и обновить состояние.
function State.ensureSynced(ctx: types.ProjectContext, syncFn: (types.ProjectContext) -> ()): boolean
	if not State.needsSync(ctx) then
		return false
	end

	syncFn(ctx)
	State.write(ctx, {
		configHash = State.currentHash(ctx),
		sherpaVersion = version.version,
		lastSync = os.time(),
	})

	return true
end

--- Обновить состояние после `sync`.
function State.markSynced(ctx: types.ProjectContext)
	State.write(ctx, {
		configHash = State.currentHash(ctx),
		sherpaVersion = version.version,
		lastSync = os.time(),
	})
end

--- Пути, которые `sync` создаёт: пригодится `doctor` и тестам.
function State.packageDirs(ctx: types.ProjectContext): { string }
	local found: { string } = {}
	for _, directory in PACKAGE_DIRS do
		if fs.exists(context.pathOf(ctx, directory)) then
			table.insert(found, directory)
		end
	end
	return found
end

return table.freeze(State)
