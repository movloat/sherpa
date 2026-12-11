--!strict
-- Реестр шаблонов: `runtime_target` → карта `путь -> содержимое`.

local luneGeneral = require("./lune_general")
local lunePackage = require("./lune_package")
local luteGeneral = require("./lute_general")
local robloxGame = require("./roblox_game")
local robloxPackage = require("./roblox_package")
local robloxPlugin = require("./roblox_plugin")
local types = require("@src/types")

local Templates = {}

export type FileSet = { [string]: string }

local REGISTRY: { [string]: FileSet } = {
	roblox_game = robloxGame.files,
	roblox_plugin = robloxPlugin.files,
	roblox_package = robloxPackage.files,
	lune_general = luneGeneral.files,
	lune_package = lunePackage.files,
	lute_general = luteGeneral.files,
	lute_package = luteGeneral.files,
}

--- Шаблон для пары runtime/target.
function Templates.get(runtime: types.Runtime, target: types.Target): FileSet
	local key = `{runtime}_{target}`
	local files = REGISTRY[key]

	if files == nil then
		return REGISTRY[`{runtime}_general`] or {}
	end

	return files
end

--- Существует ли шаблон для пары.
function Templates.has(runtime: types.Runtime, target: types.Target): boolean
	return REGISTRY[`{runtime}_{target}`] ~= nil
end

--- Все известные ключи (для тестов и диагностики).
function Templates.keys(): { string }
	local result: { string } = {}
	for key in REGISTRY do
		table.insert(result, key)
	end
	table.sort(result)
	return result
end

return table.freeze(Templates)
