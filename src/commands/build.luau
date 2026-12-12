--!strict
-- `sherpa build [--dev]`.

local pipeline = require("@core/pipeline")
local state = require("@core/state")
local sync = require("@commands/sync")
local types = require("@src/types")
local ui = require("@utils/ui")

local Build = {}

--- Build the project once.
function Build.run(ctx: types.ProjectContext, profile: types.BuildProfile)
	state.ensureSynced(ctx, function(project)
		sync.run(project, { silent = true })
	end)

	local result = pipeline.build(ctx, profile)
	local rendered = string.format("%.0fms", result.durationMs)

	if result.output then
		ui.ok(`built: {result.output} ({rendered})`)
	elseif ctx.config.project.runtime == "roblox" then
		ui.ok(`{profile} build is ready: .sherpa/dist ({rendered})`)
	else
		ui.info(
			`nothing to pre-process for {ctx.config.project.runtime}: set build.prod.output to produce an executable`
		)
	end
end

return table.freeze(Build)
