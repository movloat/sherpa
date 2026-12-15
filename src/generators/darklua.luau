-- Generators for `.sherpa/darklua.<profile>.json`.
--
-- `dev`, `prod` and every `[build.profiles.<name>]` produce one file each; the pipeline passes the
-- profile name to `darklua -c`, so a custom profile is a first-class build, not a special case.

const jsonx = require("@utils/jsonx")
const types = require("@src/types")

const Darklua = {}

--- Rule that converts `require` from `luau` paths to Roblox instances.
---
--- The `rojo_sourcemap` path resolves relative to the config itself (it lives in `.sherpa/`),
--- while `filePaths` inside the sourcemap resolve relative to the sourcemap (it lives in the project root).
const function convertRequireRule(): { [string]: types.TomlValue }
	return {
		rule = "convert_require",
		current = { name = "luau" },
		target = {
			name = "roblox",
			rojo_sourcemap = "../sourcemap.json",
			indexing_style = "wait_for_child",
		},
	}
end

const function extraRules(ctx: types.ProjectContext): { types.TomlValue }
	const result: { types.TomlValue } = {}
	const overrides = ctx.config.tools.darklua
	if overrides and overrides.extra_rules then
		for _, rule in overrides.extra_rules do
			table.insert(result, rule)
		end
	end
	return result
end

const function sortedDefine(profile: types.BuildProfileConfig): { string }
	const keys: { string } = {}
	for key in profile.define do
		table.insert(keys, key)
	end
	table.sort(keys)
	return keys
end

--- Rules for one profile.
function Darklua.generate(ctx: types.ProjectContext, profile: types.BuildProfileConfig): string
	const rules: { types.TomlValue } = {}

	if ctx.config.project.runtime == "roblox" then
		table.insert(rules, convertRequireRule())
	end

	for _, key in sortedDefine(profile) do
		const injection: types.TomlValue = {
			rule = "inject_global_value",
			identifier = key,
			value = profile.define[key],
		}
		table.insert(rules, injection)
	end

	if profile.inline_constants then
		for _, ruleName in
			{
				"compute_expression",
				"remove_unused_if_branch",
				"remove_unused_while",
				"filter_after_early_return",
			}
		do
			table.insert(rules, ruleName)
		end
	end

	if profile.minify then
		for _, ruleName in { "remove_comments", "remove_empty_do", "remove_spaces", "rename_variables" } do
			table.insert(rules, ruleName)
		end
	end

	for _, rule in extraRules(ctx) do
		table.insert(rules, rule)
	end

	return jsonx.encodePretty({ rules = rules }) .. "\n"
end

--- The `dev` profile of the project.
function Darklua.generateDev(ctx: types.ProjectContext): string
	return Darklua.generate(ctx, ctx.config.build.dev)
end

--- The `prod` profile of the project.
function Darklua.generateProd(ctx: types.ProjectContext): string
	return Darklua.generate(ctx, ctx.config.build.prod)
end

return table.freeze(Darklua)
