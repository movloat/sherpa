--!strict
-- Generator for `pesde.toml`: the minimal manifest that pesde 0.7 accepts.
--
-- pesde requires a `scope/name` name, so for a new project we take
-- `<name>/<name>` and leave a comment: the developer replaces the scope with their own.

local tomlWriter = require("@utils/toml_writer")
local types = require("@src/types")

local Pesde = {}

--- pesde environment for a sherpa target.
function Pesde.environment(config: types.SherpaConfig): string
	local runtime = config.project.runtime

	if runtime == "roblox" then
		return "roblox"
	elseif runtime == "lune" then
		return "lune"
	end

	-- Lute runs plain Luau
	return "luau"
end

--- Generate `pesde.toml` for the project.
function Pesde.generate(config: types.SherpaConfig): string
	local name = config.project.name
	local target: { [string]: types.TomlValue } = { environment = Pesde.environment(config) }

	if config.project.target == "package" then
		target.lib = "src/init.luau"
	elseif config.project.runtime == "lune" or config.project.runtime == "lute" then
		target.bin = "src/main.luau"
	end

	return "# scope/name: replace the scope with your own if you plan to publish the package.\n"
		.. tomlWriter.encode({
			name = `{name}/{name}`,
			version = "0.1.0",
			target = target,
		})
end

return table.freeze(Pesde)
