--!strict
-- darklua calls: build `src/` into `.sherpa/dist`.

local errors = require("@utils/errors")
local runner = require("@tools/runner")
local types = require("@src/types")

local Darklua = {}

local function binary(): string
	local found = runner.which("darklua")
	if found == nil then
		errors.tool("darklua", "not found in PATH")
	end
	return found :: string
end

--- Whether darklua is available.
function Darklua.available(): boolean
	return runner.which("darklua") ~= nil
end

--- Path to the profile config relative to the project root.
function Darklua.configPath(profile: types.BuildProfile): string
	return `.sherpa/darklua.{profile}.json`
end

--- Process `src/` into `outputDir` (`.sherpa/dist` by default) with the selected profile.
function Darklua.process(ctx: types.ProjectContext, profile: types.BuildProfile, outputDir: string?)
	runner.mustRun({
		binary(),
		"process",
		ctx.config.project.src,
		outputDir or ".sherpa/dist",
		"-c",
		Darklua.configPath(profile),
	}, { cwd = ctx.root }, `darklua ({profile})`)
end

return table.freeze(Darklua)
