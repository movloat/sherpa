-- `sherpa add|install|upgrade`: passthrough to pesde + post-hook sync/sourcemap.

const context = require("@core/context")
const errors = require("@utils/errors")
const fsExtra = require("@utils/fs_extra")
const pesde = require("@tools/pesde")
const rojo = require("@tools/rojo")
const rojoGenerator = require("@generators/rojo")
const state = require("@core/state")
const sync = require("@commands/sync")
const types = require("@src/types")
const ui = require("@utils/ui")

const Pkg = {}

--- Run a pesde command and update the derived configs.
function Pkg.run(ctx: types.ProjectContext, subcommand: string, args: { string }): number
	if not pesde.available() then
		errors.tool("pesde", "not found in PATH")
	end

	const argv: { string } = { subcommand }
	for _, item in args do
		table.insert(argv, item)
	end

	const code = pesde.runInherit(argv, ctx.root)
	if code ~= 0 then
		return code
	end

	state.ensureSynced(ctx, function(project)
		sync.run(project, { silent = true })
	end)

	if ctx.config.project.runtime == "roblox" then
		const projectPath = context.pathOf(ctx, "default.project.json")
		const projectText = fsExtra.readFile(projectPath)

		if projectText ~= nil then
			local linkedAny = false
			local current = projectText :: string

			for relative in rojoGenerator.linkTargets do
				if fsExtra.isDir(context.pathOf(ctx, relative)) then
					const linked = rojoGenerator.linkPath(current, relative)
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

		const ok = pcall(rojo.sourcemap, ctx)
		if not ok then
			ui.warn("could not update sourcemap.json")
		end
	end

	ui.ok(`pesde {subcommand} finished`)
	return 0
end

return table.freeze(Pkg)
