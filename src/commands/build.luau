-- `sherpa build [--profile <name>]`.

const pipeline = require("@core/pipeline")
const state = require("@core/state")
const sync = require("@commands/sync")
const tasks = require("@core/tasks")
const types = require("@src/types")
const ui = require("@utils/ui")

const Build = {}

--- Build the project once. Returns the exit code.
function Build.run(ctx: types.ProjectContext, profile: types.BuildProfile): number
	state.ensureSynced(ctx, function(project)
		sync.run(project, { silent = true })
	end)

	const hookCode = tasks.runHook(ctx, "pre_build")
	if hookCode ~= 0 then
		return hookCode
	end

	const result = pipeline.build(ctx, profile)
	const rendered = string.format("%.0fms", result.durationMs)

	if result.output then
		ui.ok(`built: {result.output} ({rendered})`)
	elseif ctx.config.project.runtime == "roblox" then
		ui.ok(`{profile} build is ready: .sherpa/dist ({rendered})`)
	else
		ui.info(
			`nothing to pre-process for {ctx.config.project.runtime}: set build.profiles.{profile}.output to produce an executable`
		)
	end

	return tasks.runHook(ctx, "post_build")
end

return table.freeze(Build)
