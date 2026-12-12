--!strict
-- `sherpa build [--profile <name>]`.

local pipeline = require("@core/pipeline")
local state = require("@core/state")
local sync = require("@commands/sync")
local tasks = require("@core/tasks")
local types = require("@src/types")
local ui = require("@utils/ui")

local Build = {}

--- Build the project once. Returns the exit code.
function Build.run(ctx: types.ProjectContext, profile: types.BuildProfile): number
	state.ensureSynced(ctx, function(project)
		sync.run(project, { silent = true })
	end)

	local hookCode = tasks.runHook(ctx, "pre_build")
	if hookCode ~= 0 then
		return hookCode
	end

	local result = pipeline.build(ctx, profile)
	local rendered = string.format("%.0fms", result.durationMs)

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
