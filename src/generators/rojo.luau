-- Generators for `default.project.json` and `.sherpa/build.project.json`.

const fs = require("@std/fs")
const path = require("@std/path")

const jsonx = require("@utils/jsonx")
const types = require("@src/types")

const Rojo = {}

const function dirExists(ctx: types.ProjectContext, relative: string): boolean
	return fs.exists(path.join(ctx.root, relative))
end

--- Build the DataModel tree for the `game` target.
const function gameTree(ctx: types.ProjectContext): { [string]: any }
	const src = ctx.config.project.src
	const tree: { [string]: any } = { ["$className"] = "DataModel" }

	const replicated: { [string]: any } = { ["$className"] = "ReplicatedStorage" }
	if dirExists(ctx, `{src}/shared`) then
		replicated.Shared = { ["$path"] = `{src}/shared` }
	end
	if dirExists(ctx, "roblox_packages") then
		replicated.Packages = { ["$path"] = "roblox_packages" }
	end
	tree.ReplicatedStorage = replicated

	const server: { [string]: any } = { ["$className"] = "ServerScriptService" }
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

--- Generate `default.project.json` for the current target.
function Rojo.generateProject(ctx: types.ProjectContext): string
	const target = ctx.config.project.target
	const project: { [string]: any } = {
		name = ctx.config.project.name,
	}

	if target == "game" then
		project.tree = gameTree(ctx)
	else
		project.tree = { ["$path"] = ctx.config.project.src }
	end

	return jsonx.encodePretty(project) .. "\n"
end

--- Rewrite a single `$path` so it stays valid from `.sherpa/`.
function Rojo.rewritePath(value: string, src: string, distFolder: string?): string
	const normalized = string.gsub(value, "\\", "/")
	const srcNormalized = string.gsub(src, "\\", "/")
	const dist = distFolder or "dist"

	if normalized == srcNormalized then
		return dist
	end

	const prefix = srcNormalized .. "/"
	if string.sub(normalized, 1, #prefix) == prefix then
		return dist .. "/" .. string.sub(normalized, #prefix + 1)
	end

	return `../{normalized}`
end

--- Recursively rewrite every `$path` in the tree.
function Rojo.rewriteTree(node: any, src: string, distFolder: string?): any
	if typeof(node) ~= "table" then
		return node
	end

	const source = node :: { [string]: any }
	const result: { [string]: any } = {}

	for key, value in source do
		if key == "$path" and type(value) == "string" then
			result[key] = Rojo.rewritePath(value :: string, src, distFolder)
		elseif typeof(value) == "table" then
			result[key] = Rojo.rewriteTree(value, src, distFolder)
		else
			result[key] = value
		end
	end

	return result
end

--- Whether a decoded Rojo tree maps `relative` somewhere (`$path` equals it, with or without `./`).
local function treeMapsPath(node: any, relative: string): boolean
	if typeof(node) ~= "table" then
		return false
	end

	for key, value in node :: { [string]: any } do
		if key == "$path" and type(value) == "string" then
			local normalized = string.gsub(value :: string, "\\", "/")
			normalized = string.gsub(normalized, "^%./", "")
			if normalized == relative then
				return true
			end
		elseif typeof(value) == "table" and treeMapsPath(value, relative) then
			return true
		end
	end

	return false
end

--- Whether `default.project.json` text already maps `relative` into the DataModel.
---
--- `sync` keeps an existing project file untouched, so a directory such as `roblox_packages`
--- that appears after the first install stays invisible to Rojo until the file is regenerated.
function Rojo.mapsPath(projectText: string, relative: string): boolean
	const ok, decoded = pcall(jsonx.decode, projectText)
	if not ok or typeof(decoded) ~= "table" then
		return false
	end

	return treeMapsPath(decoded, relative)
end

--- Where pesde package directories belong in a Rojo tree.
Rojo.linkTargets = {
	roblox_packages = { service = "ReplicatedStorage", node = "Packages" },
	roblox_server_packages = { service = "ServerScriptService", node = "ServerPackages" },
} :: { [string]: { service: string, node: string } }

--- Insert the missing `$path` for a package directory into an existing project file.
---
--- `sync` leaves a hand-edited `default.project.json` alone, so a directory that appears after
--- the first `pesde install` stays invisible to Rojo. Returns the new text, the original text
--- when nothing was missing, or `nil` when the file cannot be parsed.
function Rojo.linkPath(projectText: string, relative: string): string?
	const target = Rojo.linkTargets[relative]
	if target == nil then
		return nil
	end

	const ok, decoded = pcall(jsonx.decode, projectText)
	if not ok or typeof(decoded) ~= "table" then
		return nil
	end

	const root = decoded :: { [string]: any }
	const tree = root.tree
	if typeof(tree) ~= "table" then
		return nil
	end

	if treeMapsPath(tree, relative) then
		return projectText
	end

	const treeTable = tree :: { [string]: any }
	local parent = treeTable
	if treeTable["$className"] == "DataModel" then
		local service = treeTable[target.service]
		if typeof(service) ~= "table" then
			service = { ["$className"] = target.service }
			treeTable[target.service] = service
		end
		parent = service :: { [string]: any }
	end

	parent[target.node] = { ["$path"] = relative }
	return jsonx.encodePretty(root) .. "\n"
end

--- Generate `.sherpa/build.project.json` (or the dev variant) from `default.project.json`.
---
--- `distFolder` names the directory inside `.sherpa/` the rewritten `$path`s point at:
--- `dist` for `sherpa build`, `dist-dev` for the project `rojo serve` watches.
function Rojo.generateBuildProject(ctx: types.ProjectContext, defaultProjectText: string, distFolder: string?): string
	const ok, decoded = pcall(jsonx.decode, defaultProjectText)
	if not ok or typeof(decoded) ~= "table" then
		error(`failed to parse default.project.json: {tostring(decoded)}`, 0)
	end

	const rewritten = Rojo.rewriteTree(decoded, ctx.config.project.src, distFolder)
	return jsonx.encodePretty(rewritten) .. "\n"
end

return table.freeze(Rojo)
