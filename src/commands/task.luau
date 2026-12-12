--!strict
-- `sherpa task <name> [-- args...]`: run a `[tasks]` entry, or list the tasks.

local tasks = require("@core/tasks")
local types = require("@src/types")
local ui = require("@utils/ui")

local Task = {}

--- Print the task table, including which hooks use which task.
local function list(ctx: types.ProjectContext)
	local names = tasks.names(ctx.config)

	if #names == 0 then
		ui.info("no [tasks] in sherpa.toml")
		return
	end

	ui.header("Tasks")
	for _, name in names do
		local task = ctx.config.tasks[name] :: types.TaskConfig
		local watch = if #task.watch > 0 then ` (watch: {table.concat(task.watch, ", ")})` else ""
		print(`  {name} - {task.cmd}{watch}`)
	end

	local hooked: { string } = {}
	for _, hook in tasks.hooks do
		local hookNames = tasks.hookNames(ctx.config, hook)
		if #hookNames > 0 then
			table.insert(hooked, `{hook}: {table.concat(hookNames, ", ")}`)
		end
	end

	if #hooked > 0 then
		ui.newline()
		ui.header("Hooks")
		for _, line in hooked do
			print(`  {line}`)
		end
	end
end

--- Run a task. Returns the exit code.
function Task.run(ctx: types.ProjectContext, name: string?, extra: { string }): number
	if name == nil or name == "" then
		list(ctx)
		return 0
	end

	return tasks.run(ctx, name :: string, extra)
end

return table.freeze(Task)
