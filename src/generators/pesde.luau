-- Generator for `pesde.toml`: the minimal manifest that pesde 0.7 accepts.
--
-- Two rules drive this file:
-- * `name` is a `scope/name` pair whose halves may only contain `a-z`, `0-9` and `_`, so the
--   project name is slugified (`My Game` -> `my_game/my_game`).
-- * dependencies are resolved through a named index, and pesde does not assume one: without an
--   `[indices] default` entry every `pesde install` fails with `index named default not found in
--   manifest`. The official index is written here; point it at a private one when needed.

const toml = require("@batteries/toml")
const tomlWriter = require("@utils/toml_writer")
const types = require("@src/types")

const Pesde = {}

const VALID_NAME = "^[a-z0-9_]+/[a-z0-9_]+$"
const DEFAULT_INDEX = "https://github.com/pesde-pkg/index"

--- Turn a project name into the characters pesde accepts.
function Pesde.slug(value: string): string
	const lowered = string.lower(value)
	const replaced = string.gsub(lowered, "[^a-z0-9_]+", "_")
	local trimmed = string.gsub(replaced, "^_+", "")
	trimmed = string.gsub(trimmed, "_+$", "")

	if trimmed == "" then
		return "package"
	end

	return trimmed
end

--- `scope/name` for the project, always valid for pesde.
function Pesde.packageName(projectName: string): string
	const name = Pesde.slug(projectName)
	return `{name}/{name}`
end

--- Whether pesde accepts this `scope/name`.
function Pesde.isValidName(name: string): boolean
	return string.match(name, VALID_NAME) ~= nil
end

--- pesde environment for a sherpa target.
function Pesde.environment(config: types.SherpaConfig): string
	const runtime = config.project.runtime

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
	const target: { [string]: types.TomlValue } = { environment = Pesde.environment(config) }
	const src = config.project.src

	if config.project.target == "package" then
		target.lib = `{src}/init.luau`
		if config.project.runtime == "roblox" then
			const buildFiles: { types.TomlValue } = { src }
			target.build_files = buildFiles
		end
	elseif config.project.runtime == "lune" or config.project.runtime == "lute" then
		target.bin = config.project.entry
	end

	return "# scope/name: replace the scope with your own if you plan to publish the package.\n"
		.. "# [indices] points at the official pesde registry; change it for a private one.\n"
		.. tomlWriter.encode({
			name = Pesde.packageName(config.project.name),
			version = "0.1.0",
			indices = { default = DEFAULT_INDEX },
			target = target,
		})
end

const function decode(text: string): { [string]: unknown }?
	const ok, decoded = pcall(toml.deserialize, text)
	if not ok or typeof(decoded) ~= "table" then
		return nil
	end
	return decoded :: { [string]: unknown }
end

const function fixName(text: string, config: types.SherpaConfig, fixes: { string }): string
	const lines = string.split(text, "\n")

	for index, line in lines do
		const prefix, value, suffix = string.match(line, '^(%s*name%s*=%s*")([^"]*)(".*)$')
		if prefix ~= nil and value ~= nil and suffix ~= nil then
			if Pesde.isValidName(value) then
				return text
			end

			lines[index] = prefix .. Pesde.packageName(config.project.name) .. suffix
			table.insert(fixes, "name")
			return table.concat(lines, "\n")
		end
	end

	return text
end

const function fixIndices(text: string, fixes: { string }): string
	const manifest = decode(text)
	if manifest == nil or manifest.indices ~= nil then
		return text
	end

	if manifest.dependencies == nil and manifest.dev_dependencies == nil and manifest.peer_dependencies == nil then
		return text
	end

	const separator = if string.sub(text, -1) == "\n" then "" else "\n"
	table.insert(fixes, "indices")

	return text .. separator .. `\n[indices]\ndefault = "{DEFAULT_INDEX}"\n`
end

--- Repair an existing manifest in place, keeping every unrelated line.
---
--- Older sherpa builds wrote a name with a newline in it and never declared an index, which makes
--- pesde reject the whole project. Returns the text and the list of applied fixes (`"name"`,
--- `"indices"`).
function Pesde.repair(text: string, config: types.SherpaConfig): (string, { string })
	const fixes: { string } = {}
	local repaired = fixName(text, config, fixes)
	repaired = fixIndices(repaired, fixes)

	return repaired, fixes
end

return table.freeze(Pesde)
