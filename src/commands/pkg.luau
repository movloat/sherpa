--!strict
-- `sherpa add|install|upgrade`: passthrough to pesde + post-hook sync/sourcemap.

local context = require("@core/context")
local errors = require("@utils/errors")
local fsExtra = require("@utils/fs_extra")
local pesde = require("@tools/pesde")
local rojo = require("@tools/rojo")
local rojoGenerator = require("@generators/rojo")
local state = require("@core/state")
local sync = require("@commands/sync")
local types = require("@src/types")
local ui = require("@utils/ui")

local Pkg = {}

--- Run a pesde command and update the derived configs.
function Pkg.run(ctx: types.ProjectContext, subcommand: string, args: { string }): number
	if not pesde.available() then
		errors.tool("pesde", "not found in PATH")
	end

	local argv: { string } = { subcommand }
	for _, item in args do
		table.insert(argv, item)
	end

	local code = pesde.runInherit(argv, ctx.root)
	if code ~= 0 then
		return code
	end

	state.ensureSynced(ctx, function(project)
		sync.run(project, { silent = true })
	end)

	if ctx.config.project.runtime == "roblox" then
		local projectPath = context.pathOf(ctx, "default.project.json")
		local projectText = fsExtra.readFile(projectPath)

		if projectText ~= nil then
			local linkedAny = false
			local current = projectText :: string

			for relative in rojoGenerator.linkTargets do
				if fsExtra.isDir(context.pathOf(ctx, relative)) then
					local linked = rojoGenerator.linkPath(current, relative)
					if linked ~= nil and linked ~= current then
						current = linked
						linkedAny = true
						ui.ok(`linked {relative}/ into default.project.json`)
					end
				end
			end

			if linkedAny then
				fsExtra.writeFile(projectPath, current)
			end
		end

		local ok = pcall(rojo.sourcemap, ctx)
		if not ok then
			ui.warn("could not update sourcemap.json")
		end
	end

	ui.ok(`pesde {subcommand} finished`)
	return 0
end

return table.freeze(Pkg)
