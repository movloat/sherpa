--!strict
-- Generators for `.sherpa/darklua.dev.json` and `.sherpa/darklua.prod.json`.

local jsonx = require("@utils/jsonx")
local types = require("@src/types")

local Darklua = {}

--- Rule that converts `require` from `luau` paths to Roblox instances.
---
--- The `rojo_sourcemap` path resolves relative to the config itself (it lives in `.sherpa/`),
--- while `filePaths` inside the sourcemap resolve relative to the sourcemap (it lives in the project root).
local function convertRequireRule(): { [string]: any }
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

local function extraRules(ctx: types.ProjectContext): { any }
	local result: { any } = {}
	local overrides = ctx.config.tools.darklua
	if overrides and overrides.extra_rules then
		for _, rule in overrides.extra_rules do
			table.insert(result, rule)
		end
	end
	return result
end

local function sortedDefine(ctx: types.ProjectContext): { string }
	local keys: { string } = {}
	for key in ctx.config.build.prod.define do
		table.insert(keys, key)
	end
	table.sort(keys)
	return keys
end

--- Dev profile: require conversion only (+ custom rules).
function Darklua.generateDev(ctx: types.ProjectContext): string
	local rules: { any } = {}

	if ctx.config.project.runtime == "roblox" then
		table.insert(rules, convertRequireRule())
	end

	for _, rule in extraRules(ctx) do
		table.insert(rules, rule)
	end

	return jsonx.encodePretty({ rules = rules }) .. "\n"
end

--- Prod profile: require conversion, constants, inlining and minification.
function Darklua.generateProd(ctx: types.ProjectContext): string
	local rules: { any } = {}
	local prod = ctx.config.build.prod

	if ctx.config.project.runtime == "roblox" then
		table.insert(rules, convertRequireRule())
	end

	for _, key in sortedDefine(ctx) do
		table.insert(rules, {
			rule = "inject_global_value",
			identifier = key,
			value = prod.define[key],
		})
	end

	if prod.inline_constants then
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

	if prod.minify then
		for _, ruleName in { "remove_comments", "remove_empty_do", "remove_spaces", "rename_variables" } do
			table.insert(rules, ruleName)
		end
	end

	for _, rule in extraRules(ctx) do
		table.insert(rules, rule)
	end

	return jsonx.encodePretty({ rules = rules }) .. "\n"
end

return table.freeze(Darklua)
