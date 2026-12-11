--!strict
-- Генераторы `default.project.json` и `.sherpa/build.project.json`.

local fs = require("@std/fs")
local path = require("@std/path")

local jsonx = require("@utils/jsonx")
local types = require("@src/types")

local Rojo = {}

local function dirExists(ctx: types.ProjectContext, relative: string): boolean
	return fs.exists(path.join(ctx.root, relative))
end

--- Собрать дерево DataModel для таргета `game`.
local function gameTree(ctx: types.ProjectContext): { [string]: any }
	local src = ctx.config.project.src
	local tree: { [string]: any } = { ["$className"] = "DataModel" }

	local replicated: { [string]: any } = { ["$className"] = "ReplicatedStorage" }
	if dirExists(ctx, `{src}/shared`) then
		replicated.Shared = { ["$path"] = `{src}/shared` }
	end
	if dirExists(ctx, "roblox_packages") then
		replicated.Packages = { ["$path"] = "roblox_packages" }
	end
	tree.ReplicatedStorage = replicated

	local server: { [string]: any } = { ["$className"] = "ServerScriptService" }
	if dirExists(ctx, `{src}/server`) then
		server.Server = { ["$path"] = `{src}/server` }
	end
	if dirExists(ctx, "roblox_server_packages") then
		server.ServerPackages = { ["$path"] = "roblox_server_packages" }
	end
	tree.ServerScriptService = server

	if dirExists(ctx, `{src}/client`) then
		tree.StarterPlayer = {
			["$className"] = "StarterPlayer",
			StarterPlayerScripts = {
				["$className"] = "StarterPlayerScripts",
				Client = { ["$path"] = `{src}/client` },
			},
		}
	end

	return tree
end

--- Сгенерировать `default.project.json` для текущего таргета.
function Rojo.generateProject(ctx: types.ProjectContext): string
	local target = ctx.config.project.target
	local project: { [string]: any } = {
		name = ctx.config.project.name,
	}

	if target == "game" then
		project.tree = gameTree(ctx)
	else
		project.tree = { ["$path"] = ctx.config.project.src }
	end

	return jsonx.encodePretty(project) .. "\n"
end

--- Переписать один `$path` так, чтобы он был валиден из `.sherpa/`.
function Rojo.rewritePath(value: string, src: string): string
	local normalized = string.gsub(value, "\\", "/")
	local srcNormalized = string.gsub(src, "\\", "/")

	if normalized == srcNormalized then
		return "dist"
	end

	local prefix = srcNormalized .. "/"
	if string.sub(normalized, 1, #prefix) == prefix then
		return "dist/" .. string.sub(normalized, #prefix + 1)
	end

	return `../{normalized}`
end

--- Рекурсивно переписать все `$path` в дереве.
function Rojo.rewriteTree(node: any, src: string): any
	if typeof(node) ~= "table" then
		return node
	end

	local source = node :: { [string]: any }
	local result: { [string]: any } = {}

	for key, value in source do
		if key == "$path" and type(value) == "string" then
			result[key] = Rojo.rewritePath(value :: string, src)
		elseif typeof(value) == "table" then
			result[key] = Rojo.rewriteTree(value, src)
		else
			result[key] = value
		end
	end

	return result
end

--- Сгенерировать `.sherpa/build.project.json` из актуального `default.project.json`.
function Rojo.generateBuildProject(ctx: types.ProjectContext, defaultProjectText: string): string
	local ok, decoded = pcall(jsonx.decode, defaultProjectText)
	if not ok or typeof(decoded) ~= "table" then
		error(`не удалось разобрать default.project.json: {tostring(decoded)}`, 0)
	end

	local rewritten = Rojo.rewriteTree(decoded, ctx.config.project.src)
	return jsonx.encodePretty(rewritten) .. "\n"
end

return table.freeze(Rojo)
