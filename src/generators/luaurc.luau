--!strict
-- Генератор `.luaurc`: алиасы проекта + пакетные директории pesde + languageMode.

local fs = require("@std/fs")
local path = require("@std/path")

local jsonx = require("@utils/jsonx")
local types = require("@src/types")

local Luaurc = {}

--- Директории, которые pesde создаёт в корне проекта.
Luaurc.packageDirs = { "roblox_packages", "roblox_server_packages", "luau_packages" }

--- Привести путь алиаса к виду `./src/...` с прямыми слэшами.
function Luaurc.normalizeAliasPath(value: string): string
	local normalized = string.gsub(value, "\\", "/")
	normalized = string.gsub(normalized, "^%./", "")
	normalized = string.gsub(normalized, "/+$", "")
	return `./{normalized}`
end

--- Сгенерировать содержимое `.luaurc`.
function Luaurc.generate(ctx: types.ProjectContext): string
	local aliases: { [string]: string } = {}

	for name, target in ctx.config.aliases do
		aliases[name] = Luaurc.normalizeAliasPath(target)
	end

	for _, directory in Luaurc.packageDirs do
		if aliases[directory] == nil and fs.exists(path.join(ctx.root, directory)) then
			aliases[directory] = `./{directory}`
		end
	end

	local payload: { [string]: any } = { aliases = aliases }
	if ctx.config.check.strict then
		payload.languageMode = "strict"
	end

	return jsonx.encodePretty(payload) .. "\n"
end

return table.freeze(Luaurc)
