-- `sherpa dev`: cold start plus a `src/` watcher.
--
-- Roblox: darklua -> `.sherpa/dist-dev` and `rojo serve` (Studio picks changes up live).
-- Lune / Lute: the entrypoint is executed, then re-executed on every change. A long-running
-- entrypoint blocks the watcher while it runs, which is why `sherpa run` exists for those.
--
-- Tasks with `watch` globs run before the rebuild of the batch that touched their files, so a
-- code-generation step lands in the same pipeline pass that Studio sees.

const process = require("@lute/process")
const task = require("@lute/task")

const config = require("@core/config")
const context = require("@core/context")
const darklua = require("@tools/darklua")
const errors = require("@utils/errors")
const glob = require("@utils/glob")
const pipeline = require("@core/pipeline")
const rojo = require("@tools/rojo")
const runner = require("@tools/runner")
const state = require("@core/state")
const sync = require("@commands/sync")
const tasks = require("@core/tasks")
const types = require("@src/types")
const ui = require("@utils/ui")
const watcherModule = require("@core/watcher")

const Dev = {}

const SIGNALS: { process.Signal } = { "SIGINT", "SIGTERM", "SIGBREAK" }

--- Project-relative form of a watched path, with forward slashes.
function Dev.relativePath(root: string, absolute: string): string
	const normalizedRoot = glob.normalize(root)
	const normalized = glob.normalize(absolute)
	const prefix = normalizedRoot .. "/"

	if string.sub(normalized, 1, #prefix) == prefix then
		return string.sub(normalized, #prefix + 1)
	end

	return normalized
end

--- Start dev mode. Blocks until a signal or a `rojo serve` crash.
function Dev.run(ctx: types.ProjectContext, profileName: types.BuildProfile?)
	const profile = profileName or "dev"

	if not config.hasProfile(ctx.config, profile) then
		errors.config(
			`unknown build profile "{profile}" (available: {table.concat(config.profileNames(ctx.config), ", ")})`
		)
	end

	state.ensureSynced(ctx, function(project)
		sync.run(project, { silent = true })
	end)

	const hookCode = tasks.runHook(ctx, "pre_build")
	if hookCode ~= 0 then
		errors.config(`pre_build failed with code {hookCode}; dev mode not started`)
	end

	const startedAt = os.clock()
	pipeline.coldStart(ctx, profile)
	const coldMs = string.format("%.0fms", (os.clock() - startedAt) * 1000)
	ui.ok(`cold start done ({coldMs})`)

	local stopped = false
	local activeWatcher: watcherModule.Instance? = nil

	const function shutdown(code: number)
		if stopped then
			return
		end
		stopped = true
		if activeWatcher then
			activeWatcher:stop()
		end
		ui.info("shutting down")
		process.exit(code)
	end

	for _, signal in SIGNALS do
		pcall(function()
			process.onSignal(signal, function()
				shutdown(0)
			end)
		end)
	end

	const isRoblox = ctx.config.project.runtime == "roblox"
	const srcPath = context.srcPath(ctx)
	const srcRelative = `${ctx.config.project.src}/`
	const roots: { string } = { srcPath }
	table.insert(roots, ctx.configPath)
	if isRoblox then
		table.insert(roots, context.pathOf(ctx, "default.project.json"))
	end

	-- Globs such as `data/**/*.json` live outside `src/`, so their directories join the watch.
	for _, relative in tasks.watchRoots(ctx.config) do
		table.insert(roots, context.pathOf(ctx, relative))
	end

	const function runEntrypoint()
		const code = pipeline.runOnce(ctx)
		if code ~= 0 then
			ui.warn(`entrypoint exited with code {code}`)
		end
	end

	--- Run the watch tasks that match the changed files. Returns `true` when one failed.
	const function runWatchTasks(batch: watcherModule.Batch): boolean
		const changed: { string } = {}
		for _, absolute in batch.files do
			table.insert(changed, Dev.relativePath(ctx.root, absolute))
		end

		for _, name in tasks.matchingTasks(ctx.config, changed) do
			const taskConfig = ctx.config.tasks[name] :: types.TaskConfig
			ui.info(`task {name} (watched files changed)`)
			const code = runner.shellInherit(taskConfig.cmd, { cwd = ctx.root })
			if code ~= 0 then
				ui.error(`task "{name}" exited with code {code}`)
				return true
			end
		end

		return false
	end

	const function rebuild(batch: watcherModule.Batch)
		const rebuildStarted = os.clock()

		if runWatchTasks(batch) then
			return
		end

		if not isRoblox then
			local touchesSource = false
			for _, absolute in batch.files do
				const relative = Dev.relativePath(ctx.root, absolute)
				if string.sub(relative, 1, #srcRelative) == srcRelative or relative == ctx.config.project.entry then
					touchesSource = true
				end
			end

			if batch.renamed or touchesSource then
				runEntrypoint()
			end
			return
		end

		const ok, err = pcall(function()
			if batch.renamed then
				pipeline.refreshDevProject(ctx)
				rojo.sourcemap(ctx)
			end
			darklua.process(ctx, profile, pipeline.devDist)
		end)

		if ok then
			ui.ms("rebuilt", rebuildStarted)
		else
			ui.error(`build failed: {tostring(err)}`)
		end
	end

	activeWatcher = watcherModule.new(roots, rebuild, 80)

	if isRoblox then
		const port = config.rojoPort(ctx.config)
		ui.info(`rojo serve on port {port}`)

		task.spawn(function()
			const code = rojo.serve(ctx, port)
			ui.warn(`rojo serve exited with code {code}`)
			shutdown(if code == 0 then 0 else 1)
		end)
	else
		ui.info(`watching {ctx.config.project.src}/; reruns on change (Ctrl+C to stop)`)
		runEntrypoint()
	end

	while not stopped do
		task.wait(0.2)
	end
end

return table.freeze(Dev)
