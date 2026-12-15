-- Generator for `.luaurc`: project aliases + pesde package directories + languageMode.

const fs = require("@std/fs")
const path = require("@std/path")

const jsonx = require("@utils/jsonx")
const types = require("@src/types")

const Luaurc = {}

--- Directories that pesde creates in the project root.
Luaurc.packageDirs = { "roblox_packages", "roblox_server_packages", "luau_packages" }

--- Short aliases for the Roblox package directories: `@pkg/*` and `@spkg/*`.
Luaurc.packageAliases = {
	roblox_packages = "pkg",
	roblox_server_packages = "spkg",
} :: { [string]: string }

--- Normalize an alias path to the `./src/...` form with forward slashes.
function Luaurc.normalizeAliasPath(value: string): string
	local normalized = string.gsub(value, "\\", "/")
	normalized = string.gsub(normalized, "^%./", "")
	normalized = string.gsub(normalized, "/+$", "")
	return `./{normalized}`
end

--- Generate the contents of `.luaurc`.
---
--- `runtimeAliases` come from `core/typedefs`: `lune`/`lute` typedef generators expect their
--- libraries to be importable as `@lune/*` and `@std/*`, and those aliases point at a
--- home-relative typedef directory (`~/.lute/typedefs/<version>/std`). They are added verbatim:
--- normalizing them would turn a home path into a project-relative one. A user alias of the same
--- name wins.
function Luaurc.generate(ctx: types.ProjectContext, runtimeAliases: { [string]: string }?): string
	const aliases: { [string]: string } = {}

	for name, target in ctx.config.aliases do
		aliases[name] = Luaurc.normalizeAliasPath(target)
	end

	for _, directory in Luaurc.packageDirs do
		if aliases[directory] == nil and fs.exists(path.join(ctx.root, directory)) then
			aliases[directory] = `./{directory}`
		end
	end

	-- Roblox code imports packages through the short `@pkg`/`@spkg` names; a user alias with the
	-- same name always wins.
	if ctx.config.project.runtime == "roblox" then
		for directory, shortName in Luaurc.packageAliases do
			if aliases[shortName] == nil and fs.exists(path.join(ctx.root, directory)) then
				aliases[shortName] = `./{directory}`
			end
		end
	end

	if runtimeAliases then
		for name, target in runtimeAliases do
			if aliases[name] == nil then
				aliases[name] = target
			end
		end
	end

	const payload: { [string]: unknown } = { aliases = aliases }
	if ctx.config.check.strict then
		payload.languageMode = "strict"
	end

	return jsonx.encodePretty(payload) .. "\n"
end

return table.freeze(Luaurc)
