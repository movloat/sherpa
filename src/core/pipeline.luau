--!strict
-- Оркестрация сборки: sourcemap → darklua → (rojo build).

local path = require("@std/path")

local context = require("@core/context")
local darklua = require("@tools/darklua")
local fsExtra = require("@utils/fs_extra")
local rojo = require("@tools/rojo")
local rojoGenerator = require("@generators/rojo")
local types = require("@src/types")

local Pipeline = {}

export type BuildResult = {
	durationMs: number,
	output: string?,
}

local function elapsedMs(startedAt: number): number
	return (os.clock() - startedAt) * 1000
end

--- Перегенерировать `.sherpa/build.project.json` из `default.project.json`.
function Pipeline.refreshBuildProject(ctx: types.ProjectContext)
	if ctx.config.project.runtime ~= "roblox" then
		return
	end

	local defaultProject = fsExtra.readFile(context.pathOf(ctx, "default.project.json"))
	if defaultProject == nil then
		return
	end

	local buildProject = rojoGenerator.generateBuildProject(ctx, defaultProject :: string)
	fsExtra.writeIfChanged(ctx.buildProjectPath, buildProject)
end

--- Cold start dev-режима: чистая пересборка `dist` и sourcemap.
function Pipeline.coldStart(ctx: types.ProjectContext, profile: types.BuildProfile): BuildResult
	local startedAt = os.clock()

	fsExtra.cleanDir(ctx.distDir)

	if ctx.config.project.runtime == "roblox" then
		rojo.sourcemap(ctx)
	end

	darklua.process(ctx, profile)

	return { durationMs = elapsedMs(startedAt), output = nil }
end

--- Разовая сборка. При `prod` и заданном `build.prod.output` дополнительно собирает `.rbxl`.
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
