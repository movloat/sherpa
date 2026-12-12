--!strict
-- `sherpa run [-- args...]`: run the entrypoint once on the project runtime.

local errors = require("@utils/errors")
local pipeline = require("@core/pipeline")
local state = require("@core/state")
local sync = require("@commands/sync")
local types = require("@src/types")
local ui = require("@utils/ui")

local Run = {}

--- Run the project entrypoint. Returns the process exit code.
function Run.run(ctx: types.ProjectContext, extra: { string }): number
	if ctx.config.project.runtime == "roblox" then
		errors.usage("run: the roblox runtime has no local entrypoint; use 'sherpa dev' or 'sherpa build'")
	end

	state.ensureSynced(ctx, function(project)
		sync.run(project, { silent = true })
	end)

	ui.info(`running {ctx.config.project.entry}`)

	return pipeline.runOnce(ctx, extra)
end

return table.freeze(Run)
