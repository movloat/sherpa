--!strict
-- Template registry: `runtime_target` -> map of `path -> contents`.

local luneGeneral = require("./lune_general")
local lunePackage = require("./lune_package")
local luteGeneral = require("./lute_general")
local lutePackage = require("./lute_package")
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
	lute_package = lutePackage.files,
}

--- Template for a runtime/target pair.
function Templates.get(runtime: types.Runtime, target: types.Target): FileSet
	local key = `{runtime}_{target}`
	local files = REGISTRY[key]

	if files == nil then
		return REGISTRY[`{runtime}_general`] or {}
	end

	return files
end

--- Whether a template exists for the pair.
function Templates.has(runtime: types.Runtime, target: types.Target): boolean
	return REGISTRY[`{runtime}_{target}`] ~= nil
end

--- All known keys (for tests and diagnostics).
function Templates.keys(): { string }
	local result: { string } = {}
	for key in REGISTRY do
		table.insert(result, key)
	end
	table.sort(result)
	return result
end

return table.freeze(Templates)
