--!strict
-- `sherpa dev`: cold start, watcher for `src/`, and `rojo serve`.

local process = require("@lute/process")
local task = require("@lute/task")

local config = require("@core/config")
local context = require("@core/context")
local darklua = require("@tools/darklua")
local pipeline = require("@core/pipeline")
local rojo = require("@tools/rojo")
local state = require("@core/state")
local sync = require("@commands/sync")
local types = require("@src/types")
local ui = require("@utils/ui")
local watcherModule = require("@core/watcher")

local Dev = {}

local SIGNALS: { string } = { "SIGINT", "SIGTERM", "SIGBREAK" }

--- Start dev mode. Blocks until a signal or a `rojo serve` crash.
function Dev.run(ctx: types.ProjectContext)
	state.ensureSynced(ctx, function(project)
		sync.run(project, { silent = true })
	end)

	local startedAt = os.clock()
	pipeline.coldStart(ctx, "dev")
	local coldMs = string.format("%.0fms", (os.clock() - startedAt) * 1000)
	ui.ok(`cold start done ({coldMs})`)

	local stopped = false
	local activeWatcher: watcherModule.Instance? = nil

	local function shutdown(code: number)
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
			process.onSignal(signal :: any, function()
				shutdown(0)
			end)
		end)
	end

	local isRoblox = ctx.config.project.runtime == "roblox"
	local srcPath = context.srcPath(ctx)
	local roots: { string } = { srcPath }
	table.insert(roots, ctx.configPath)
	if isRoblox then
		table.insert(roots, context.pathOf(ctx, "default.project.json"))
	end

	local function rebuild(batch: watcherModule.Batch)
		local rebuildStarted = os.clock()

		local ok, err = pcall(function()
			if batch.renamed then
				pipeline.refreshDevProject(ctx)
				if isRoblox then
					rojo.sourcemap(ctx)
				end
			end
			darklua.process(ctx, "dev", pipeline.devDist)
		end)

		if ok then
			ui.ms("rebuilt", rebuildStarted)
		else
			ui.error(`build failed: {tostring(err)}`)
		end
	end

	activeWatcher = watcherModule.new(roots, rebuild, 80)

	if isRoblox then
		local port = config.rojoPort(ctx.config)
		ui.info(`rojo serve on port {port}`)

		task.spawn(function()
			local code = rojo.serve(ctx, port)
			ui.warn(`rojo serve exited with code {code}`)
			shutdown(if code == 0 then 0 else 1)
		end)
	else
		ui.info("rojo is not needed: runtime without Roblox")
	end

	while not stopped do
		task.wait(0.2)
	end
end

return table.freeze(Dev)
