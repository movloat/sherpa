-- Template registry: `runtime_target` -> map of `path -> contents`.

const luneGeneral = require("./lune_general")
const lunePackage = require("./lune_package")
const luteGeneral = require("./lute_general")
const lutePackage = require("./lute_package")
const robloxGame = require("./roblox_game")
const robloxPackage = require("./roblox_package")
const robloxPlugin = require("./roblox_plugin")
const types = require("@src/types")

const Templates = {}

export type FileSet = { [string]: string }

const REGISTRY: { [string]: FileSet } = {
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
	const key = `{runtime}_{target}`
	const files = REGISTRY[key]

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
	const result: { string } = {}
	for key in REGISTRY do
		table.insert(result, key)
	end
	table.sort(result)
	return result
end

return table.freeze(Templates)
