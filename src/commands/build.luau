--!strict
-- `sherpa build [--dev]`.

local pipeline = require("@core/pipeline")
local state = require("@core/state")
local sync = require("@commands/sync")
local types = require("@src/types")
local ui = require("@utils/ui")

local Build = {}

--- Разовая сборка проекта.
function Build.run(ctx: types.ProjectContext, profile: types.BuildProfile)
	state.ensureSynced(ctx, function(project)
		sync.run(project, { silent = true })
	end)

	local result = pipeline.build(ctx, profile)
	local rendered = string.format("%.0fms", result.durationMs)

	if result.output then
		ui.ok(`собрано: {result.output} ({rendered})`)
	else
		ui.ok(`сборка {profile} готова: .sherpa/dist ({rendered})`)
	end
end

return table.freeze(Build)
