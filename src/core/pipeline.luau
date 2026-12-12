--!strict
-- Build orchestration: sourcemap -> darklua -> (rojo build).

local path = require("@std/path")

local context = require("@core/context")
local darklua = require("@tools/darklua")
local fsExtra = require("@utils/fs_extra")
local rojo = require("@tools/rojo")
local rojoGenerator = require("@generators/rojo")
local types = require("@src/types")

local Pipeline = {}

--- Relative directory darklua writes for `sherpa dev`; kept apart from `.sherpa/dist` so a
--- concurrent `sherpa build` cannot pull files out from under the running Rojo server.
Pipeline.devDist = ".sherpa/dist-dev"

export type BuildResult = {
	durationMs: number,
	output: string?,
}

local function elapsedMs(startedAt: number): number
	return (os.clock() - startedAt) * 1000
end

local function rojoProjectText(ctx: types.ProjectContext): string?
	return fsExtra.readFile(context.pathOf(ctx, "default.project.json"))
end

--- Regenerate `.sherpa/build.project.json` from `default.project.json`.
function Pipeline.refreshBuildProject(ctx: types.ProjectContext)
	if ctx.config.project.runtime ~= "roblox" then
		return
	end

	local defaultProject = rojoProjectText(ctx)
	if defaultProject == nil then
		return
	end

	local buildProject = rojoGenerator.generateBuildProject(ctx, defaultProject :: string)
	fsExtra.writeIfChanged(ctx.buildProjectPath, buildProject)
end

--- Regenerate `.sherpa/dev.project.json`, the project `rojo serve` watches.
function Pipeline.refreshDevProject(ctx: types.ProjectContext)
	if ctx.config.project.runtime ~= "roblox" then
		return
	end

	local defaultProject = rojoProjectText(ctx)
	if defaultProject == nil then
		return
	end

	local devProject = rojoGenerator.generateBuildProject(ctx, defaultProject :: string, "dist-dev")
	fsExtra.writeIfChanged(ctx.devProjectPath, devProject)
end

--- Cold start of dev mode: clean rebuild of the dev `dist` and the sourcemap.
function Pipeline.coldStart(ctx: types.ProjectContext, profile: types.BuildProfile): BuildResult
	local startedAt = os.clock()

	fsExtra.cleanDir(ctx.distDevDir)
	Pipeline.refreshDevProject(ctx)

	if ctx.config.project.runtime == "roblox" then
		-- `build.dev.sourcemap` controls the refresh; a missing file is always generated,
		-- because darklua converts `require` through it.
		if ctx.config.build.dev.sourcemap or not fsExtra.isFile(ctx.sourcemapPath) then
			rojo.sourcemap(ctx)
		end
	end

	darklua.process(ctx, profile, Pipeline.devDist)

	return { durationMs = elapsedMs(startedAt), output = nil }
end

--- One-shot build. With `prod` and a configured `build.prod.output`, also builds an `.rbxl`.
function Pipeline.build(ctx: types.ProjectContext, profile: types.BuildProfile): BuildResult
	local startedAt = os.clock()

	fsExtra.cleanDir(ctx.distDir)
	Pipeline.refreshBuildProject(ctx)

	if ctx.config.project.runtime == "roblox" then
		rojo.sourcemap(ctx)
	end

	darklua.process(ctx, profile)

	local output: string? = nil
	local configuredOutput = ctx.config.build.prod.output

	if ctx.config.project.runtime == "roblox" and profile == "prod" and configuredOutput then
		local target = configuredOutput :: string
		if not path.isAbsolute(target) then
			target = context.pathOf(ctx, target)
		end
		fsExtra.ensureParent(target)
		rojo.build(ctx, target)
		output = target
	end

	return { durationMs = elapsedMs(startedAt), output = output }
end

return table.freeze(Pipeline)
