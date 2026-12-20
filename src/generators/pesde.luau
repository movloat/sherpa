-- Generator for `pesde.toml`: the minimal manifest that pesde 0.7 accepts.
--
-- Two rules drive this file:
-- * `name` is a `scope/name` pair whose halves may only contain `a-z`, `0-9` and `_`, so the
--   project name is slugified (`My Game` -> `my_game/my_game`).
-- * dependencies are resolved through a named index, and pesde does not assume one: without an
--   `[indices] default` entry every `pesde install` fails with `index named default not found in
--   manifest`. The official index is written here; point it at a private one when needed.

const toml = require("@batteries/toml")
const tomlSections = require("@utils/toml_sections")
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

const function indicesFor(packages: types.PackagesConfig): { [string]: types.TomlValue }
	const result: { [string]: types.TomlValue } = {}
	for name, url in packages.indices do
		result[name] = url
	end

	const hasDependencies = next(packages.dependencies) ~= nil
		or next(packages.dev_dependencies) ~= nil
		or next(packages.peer_dependencies) ~= nil
	if next(result) == nil or (hasDependencies and result.default == nil) then
		result.default = DEFAULT_INDEX
	end
	return result
end

const function defaultIndices(): { [string]: types.TomlValue }
	return { default = DEFAULT_INDEX }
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

	const document: { [string]: types.TomlValue } = {
		name = Pesde.packageName(config.project.name),
		version = "0.1.0",
		indices = if config.packages ~= nil
			then indicesFor(config.packages :: types.PackagesConfig)
			else defaultIndices(),
		target = target,
	}

	if config.packages ~= nil then
		const packages = config.packages :: types.PackagesConfig
		if next(packages.dependencies) ~= nil then
			document.dependencies = packages.dependencies :: { [string]: types.TomlValue }
		end
		if next(packages.dev_dependencies) ~= nil then
			document.dev_dependencies = packages.dev_dependencies :: { [string]: types.TomlValue }
		end
		if next(packages.peer_dependencies) ~= nil then
			document.peer_dependencies = packages.peer_dependencies :: { [string]: types.TomlValue }
		end
	end

	return "# scope/name: replace the scope with your own if you plan to publish the package.\n"
		.. "# [indices] points at the official pesde registry; change it for a private one.\n"
		.. tomlWriter.encode(document)
end

const function dependencyBlock(name: string, dependencies: types.PackageDependencies): string
	if next(dependencies) == nil then
		return ""
	end
	const section: { [string]: types.TomlValue } = {}
	section[name] = dependencies :: { [string]: types.TomlValue }
	return tomlWriter.encode(section)
end

--- Rewrite the dependency and index sections of an existing manifest from `[packages]`.
function Pesde.applyPackages(text: string, config: types.SherpaConfig): string
	if config.packages == nil then
		return text
	end

	const packages = config.packages :: types.PackagesConfig
	local result = text
	result = tomlSections.upsert(result, "dependencies", dependencyBlock("dependencies", packages.dependencies), true)
	result = tomlSections.upsert(
		result,
		"dev_dependencies",
		dependencyBlock("dev_dependencies", packages.dev_dependencies),
		true
	)
	result = tomlSections.upsert(
		result,
		"peer_dependencies",
		dependencyBlock("peer_dependencies", packages.peer_dependencies),
		true
	)
	result = tomlSections.upsert(result, "indices", tomlWriter.encode({ indices = indicesFor(packages) }), true)
	return result
end

const function readDependencyTable(raw: unknown): types.PackageDependencies
	const result: types.PackageDependencies = {}
	if typeof(raw) ~= "table" then
		return result
	end
	for alias, value in raw :: { [any]: unknown } do
		if type(alias) == "string" and typeof(value) == "table" then
			result[alias :: string] = value :: types.DependencySpec
		end
	end
	return result
end

--- Read the dependency sections of a `pesde.toml` manifest back into the config shape.
function Pesde.readPackages(text: string): types.PackagesConfig
	const result: types.PackagesConfig = {
		dependencies = {},
		dev_dependencies = {},
		peer_dependencies = {},
		indices = {},
	}

	const ok, decoded = pcall(toml.deserialize, text)
	if not ok or typeof(decoded) ~= "table" then
		return result
	end

	const raw = decoded :: { [string]: unknown }
	result.dependencies = readDependencyTable(raw.dependencies)
	result.dev_dependencies = readDependencyTable(raw.dev_dependencies)
	result.peer_dependencies = readDependencyTable(raw.peer_dependencies)

	if typeof(raw.indices) == "table" then
		for name, url in raw.indices :: { [any]: unknown } do
			if type(name) == "string" and type(url) == "string" then
				result.indices[name :: string] = url :: string
			end
		end
	end

	return result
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
