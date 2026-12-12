--!strict
-- Build orchestration: sourcemap -> darklua -> (rojo build).

local path = require("@std/path")

local config = require("@core/config")
local context = require("@core/context")
local darklua = require("@tools/darklua")
local errors = require("@utils/errors")
local fsExtra = require("@utils/fs_extra")
local lune = require("@tools/lune")
local lute = require("@tools/lute")
local rojo = require("@tools/rojo")
local rojoGenerator = require("@generators/rojo")
local runner = require("@tools/runner")
local types = require("@src/types")
local ui = require("@utils/ui")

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
---
--- Only Roblox projects need it: the Lune and Lute dev loops execute the sources directly,
--- so there is nothing to pre-process.
function Pipeline.coldStart(ctx: types.ProjectContext, profile: types.BuildProfile): BuildResult
	local startedAt = os.clock()

	if ctx.config.project.runtime ~= "roblox" then
		return { durationMs = elapsedMs(startedAt), output = nil }
	end

	fsExtra.cleanDir(ctx.distDevDir)
	Pipeline.refreshDevProject(ctx)

	-- `build.dev.sourcemap` controls the refresh; a missing file is always generated,
	-- because darklua converts `require` through it.
	if ctx.config.build.dev.sourcemap or not fsExtra.isFile(ctx.sourcemapPath) then
		rojo.sourcemap(ctx)
	end

	darklua.process(ctx, profile, Pipeline.devDist)

	return { durationMs = elapsedMs(startedAt), output = nil }
end

--- One-shot build with a named profile.
---
--- Roblox: `rojo sourcemap` -> darklua (the profile's rules) -> `.sherpa/dist`, then `rojo build`
--- into `build.profiles.<name>.output`. Lune and Lute have no require conversion or minification
--- step: their own compilers read the sources directly and emit the executable named by the
--- profile's `output`.
function Pipeline.build(ctx: types.ProjectContext, profileName: types.BuildProfile): BuildResult
	local startedAt = os.clock()
	local runtime = ctx.config.project.runtime
	local profile = config.buildProfile(ctx.config, profileName)

	if profile == nil then
		errors.config(
			`unknown build profile "{profileName}" (available: {table.concat(config.profileNames(ctx.config), ", ")})`
		)
	end
	local resolved = profile :: types.BuildProfileConfig

	if runtime == "roblox" then
		fsExtra.cleanDir(ctx.distDir)
		Pipeline.refreshBuildProject(ctx)
		rojo.sourcemap(ctx)
		darklua.process(ctx, profileName)
	end

	local output: string? = nil
	local configuredOutput = resolved.output

	if configuredOutput then
		local target = configuredOutput
		if not path.isAbsolute(target) then
			target = context.pathOf(ctx, target)
		end
		fsExtra.ensureParent(target)

		-- Both compilers reject an absolute entry path: Lute bundles the entry by its relative
		-- name, and an absolute one produces a binary that fails at runtime with
		-- "could not reset to requiring context". The process therefore runs from the project
		-- root and names the entry relative to it.
		local entry = ctx.config.project.entry

		if runtime == "roblox" then
			rojo.build(ctx, target)
		elseif runtime == "lune" then
			lune.ensure()
			ui.warn("lune build cannot bundle require; use it only for single-file entrypoints")
			runner.mustRun(lune.buildCommand(entry, target), { cwd = ctx.root }, "lune build")
		else
			lute.ensure()
			runner.mustRun(lute.compileCommand(entry, target), { cwd = ctx.root }, "lute compile")
		end

		output = target
	end

	return { durationMs = elapsedMs(startedAt), output = output }
end

--- Run the entrypoint once with the runtime's own interpreter (`sherpa run` and `sherpa dev`).
--- Returns the process exit code.
function Pipeline.runOnce(ctx: types.ProjectContext, extra: { string }?): number
	local runtime = ctx.config.project.runtime
	if runtime == "roblox" then
		error("sherpa run is only available for the lune and lute runtimes", 0)
	end

	-- Relative to the project root, for the same reason the compilers need it (see `build`).
	local entry = ctx.config.project.entry
	local argv: { string }
	if runtime == "lune" then
		lune.ensure()
		argv = lune.runCommand(entry, extra)
	else
		lute.ensure()
		argv = lute.runCommand(entry, extra)
	end

	return runner.runInherit(argv, { cwd = ctx.root })
end

return table.freeze(Pipeline)
