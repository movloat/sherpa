-- Rewrite the declarative `[tools]` and `[packages]` sections of `sherpa.toml`.

const tomlSections = require("@utils/toml_sections")
const tomlWriter = require("@utils/toml_writer")
const types = require("@src/types")

const Manifest = {}

const LEGACY_TOOL_OPTIONS = { "stylua", "darklua", "rojo", "rocale" }

const function packagesToToml(packages: types.PackagesConfig): { [string]: types.TomlValue }
	const result: { [string]: types.TomlValue } = {}

	if next(packages.dependencies) ~= nil then
		result.dependencies = packages.dependencies :: { [string]: types.TomlValue }
	end
	if next(packages.dev_dependencies) ~= nil then
		result.dev_dependencies = packages.dev_dependencies :: { [string]: types.TomlValue }
	end
	if next(packages.peer_dependencies) ~= nil then
		result.peer_dependencies = packages.peer_dependencies :: { [string]: types.TomlValue }
	end
	if next(packages.indices) ~= nil then
		result.indices = packages.indices :: { [string]: types.TomlValue }
	end

	return result
end

--- Write an explicit `[tools]` pin list, migrating legacy `[tools.<option>]` tables first.
function Manifest.writeTools(text: string, pins: types.ToolPins): string
	local migrated = text
	for _, name in LEGACY_TOOL_OPTIONS do
		migrated = tomlSections.renamePrefix(migrated, `tools.{name}`, `tool_options.{name}`)
	end

	const block = tomlWriter.encode({ tools = pins :: { [string]: types.TomlValue } })
	return tomlSections.upsert(migrated, "tools", block, true)
end

--- Write the `[packages]` sections that drive `pesde.toml`.
function Manifest.writePackages(text: string, packages: types.PackagesConfig): string
	const block = tomlWriter.encode({ packages = packagesToToml(packages) })
	return tomlSections.upsert(text, "packages", block, true)
end

return table.freeze(Manifest)
