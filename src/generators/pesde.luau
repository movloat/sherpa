--!strict
-- Generator for `pesde.toml`: the minimal manifest that pesde 0.7 accepts.
--
-- pesde requires a `scope/name` pair, and both halves may only contain `a-z`, `0-9` and `_`.
-- A project name such as `My Game` or a name that picked up a newline from a pasted prompt
-- answer is not a valid scope, so it is slugified here: `My Game` -> `my_game/my_game`.
-- The comment in the generated file still asks the developer to replace the scope.

local tomlWriter = require("@utils/toml_writer")
local types = require("@src/types")

local Pesde = {}

local VALID_NAME = "^[a-z0-9_]+/[a-z0-9_]+$"

--- Turn a project name into the characters pesde accepts.
function Pesde.slug(value: string): string
	local lowered = string.lower(value)
	local replaced = string.gsub(lowered, "[^a-z0-9_]+", "_")
	local trimmed = string.gsub(replaced, "^_+", "")
	trimmed = string.gsub(trimmed, "_+$", "")

	if trimmed == "" then
		return "package"
	end

	return trimmed
end

--- `scope/name` for the project, always valid for pesde.
function Pesde.packageName(projectName: string): string
	local name = Pesde.slug(projectName)
	return `{name}/{name}`
end

--- Whether pesde accepts this `scope/name`.
function Pesde.isValidName(name: string): boolean
	return string.match(name, VALID_NAME) ~= nil
end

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
	local target: { [string]: types.TomlValue } = { environment = Pesde.environment(config) }

	if config.project.target == "package" then
		target.lib = "src/init.luau"
	elseif config.project.runtime == "lune" or config.project.runtime == "lute" then
		target.bin = "src/main.luau"
	end

	return "# scope/name: replace the scope with your own if you plan to publish the package.\n"
		.. tomlWriter.encode({
			name = Pesde.packageName(config.project.name),
			version = "0.1.0",
			target = target,
		})
end

--- Replace an invalid `name` in an existing manifest, keeping every other line.
---
--- Older sherpa builds could write a name with a newline in it, which makes pesde fail to load
--- the project at all. Returns the text and whether it changed.
function Pesde.repair(text: string, config: types.SherpaConfig): (string, boolean)
	local lines = string.split(text, "\n")

	for index, line in lines do
		local prefix, value, suffix = string.match(line, '^(%s*name%s*=%s*")([^"]*)(".*)$')
		if prefix ~= nil and value ~= nil and suffix ~= nil then
			if Pesde.isValidName(value) then
				return text, false
			end

			lines[index] = prefix .. Pesde.packageName(config.project.name) .. suffix
			return table.concat(lines, "\n"), true
		end
	end

	return text, false
end

return table.freeze(Pesde)
