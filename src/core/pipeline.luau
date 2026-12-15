-- Build orchestration: sourcemap -> darklua -> (rojo build).

const path = require("@std/path")

const config = require("@core/config")
const context = require("@core/context")
const darklua = require("@tools/darklua")
const errors = require("@utils/errors")
const fsExtra = require("@utils/fs_extra")
const lune = require("@tools/lune")
const lute = require("@tools/lute")
const rojo = require("@tools/rojo")
const rojoGenerator = require("@generators/rojo")
const runner = require("@tools/runner")
const types = require("@src/types")
const ui = require("@utils/ui")

const Pipeline = {}

--- Relative directory darklua writes for `sherpa dev`; kept apart from `.sherpa/dist` so a
--- concurrent `sherpa build` cannot pull files out from under the running Rojo server.
Pipeline.devDist = ".sherpa/dist-dev"

export type BuildResult = {
	durationMs: number,
	output: string?,
}

const function elapsedMs(startedAt: number): number
	return (os.clock() - startedAt) * 1000
end

const function rojoProjectText(ctx: types.ProjectContext): string?
	return fsExtra.readFile(context.pathOf(ctx, "default.project.json"))
end

--- Regenerate `.sherpa/build.project.json` from `default.project.json`.
function Pipeline.refreshBuildProject(ctx: types.ProjectContext)
	if ctx.config.project.runtime ~= "roblox" then
		return
	end

	const defaultProject = rojoProjectText(ctx)
	if defaultProject == nil then
		return
	end

	const buildProject = rojoGenerator.generateBuildProject(ctx, defaultProject :: string)
	fsExtra.writeIfChanged(ctx.buildProjectPath, buildProject)
end

--- Regenerate `.sherpa/dev.project.json`, the project `rojo serve` watches.
function Pipeline.refreshDevProject(ctx: types.ProjectContext)
	if ctx.config.project.runtime ~= "roblox" then
		return
	end

	const defaultProject = rojoProjectText(ctx)
	if defaultProject == nil then
		return
	end

	const devProject = rojoGenerator.generateBuildProject(ctx, defaultProject :: string, "dist-dev")
	fsExtra.writeIfChanged(ctx.devProjectPath, devProject)
end

--- Cold start of dev mode: clean rebuild of the dev `dist` and the sourcemap.
---
--- Only Roblox projects need it: the Lune and Lute dev loops execute the sources directly,
--- so there is nothing to pre-process.
function Pipeline.coldStart(ctx: types.ProjectContext, profile: types.BuildProfile): BuildResult
	const startedAt = os.clock()

	if ctx.config.project.runtime ~= "roblox" then
		return { durationMs = elapsedMs(startedAt), output = nil }
	end

	const resolved = config.buildProfile(ctx.config, profile)
	if resolved == nil then
		errors.config(
			`unknown build profile "{profile}" (available: {table.concat(config.profileNames(ctx.config), ", ")})`
		)
	end
	const profileConfig = resolved :: types.BuildProfileConfig

	fsExtra.cleanDir(ctx.distDevDir)
	Pipeline.refreshDevProject(ctx)

	-- The selected profile's `sourcemap` controls the refresh; a missing file is always generated,
	-- because darklua converts `require` through it.
	if profileConfig.sourcemap or not fsExtra.isFile(ctx.sourcemapPath) then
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
	const startedAt = os.clock()
	const runtime = ctx.config.project.runtime
	const profile = config.buildProfile(ctx.config, profileName)

	if profile == nil then
		errors.config(
			`unknown build profile "{profileName}" (available: {table.concat(config.profileNames(ctx.config), ", ")})`
		)
	end
	const resolved = profile :: types.BuildProfileConfig

	if runtime == "roblox" then
		fsExtra.cleanDir(ctx.distDir)
		Pipeline.refreshBuildProject(ctx)
		rojo.sourcemap(ctx)
		darklua.process(ctx, profileName)
	end

	local output: string? = nil
	const configuredOutput = resolved.output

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
		const entry = ctx.config.project.entry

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
	const runtime = ctx.config.project.runtime
	if runtime == "roblox" then
		error("sherpa run is only available for the lune and lute runtimes", 0)
	end

	-- Relative to the project root, for the same reason the compilers need it (see `build`).
	const entry = ctx.config.project.entry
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
