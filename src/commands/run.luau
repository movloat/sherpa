-- `sherpa run [-- args...]`: run the entrypoint once on the project runtime.

const errors = require("@utils/errors")
const pipeline = require("@core/pipeline")
const state = require("@core/state")
const sync = require("@commands/sync")
const types = require("@src/types")
const ui = require("@utils/ui")

const Run = {}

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
