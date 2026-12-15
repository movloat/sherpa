-- `sherpa task <name> [-- args...]`: run a `[tasks]` entry, or list the tasks.

const tasks = require("@core/tasks")
const types = require("@src/types")
const ui = require("@utils/ui")

const Task = {}

--- Print the task table, including which hooks use which task.
const function list(ctx: types.ProjectContext)
	const names = tasks.names(ctx.config)

	if #names == 0 then
		ui.info("no [tasks] in sherpa.toml")
		return
	end

	ui.header("Tasks")
	for _, name in names do
		const task = ctx.config.tasks[name] :: types.TaskConfig
		const watch = if #task.watch > 0 then ` (watch: {table.concat(task.watch, ", ")})` else ""
		print(`  {name} - {task.cmd}{watch}`)
	end

	const hooked: { string } = {}
	for _, hook in tasks.hooks do
		const hookNames = tasks.hookNames(ctx.config, hook)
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
