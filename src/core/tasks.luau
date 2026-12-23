-- `[tasks]` and `[hooks]`: running project command lines around the pipeline.
--
-- Tasks are command lines, not argument lists, so they run through the platform shell
-- (`cmd /c`, `sh -c`). Arguments forwarded from `sherpa task <name> -- ...` are quoted when they
-- contain anything outside a conservative safe set; that is enough for flags and paths, and it is
-- documented as the one place where shell semantics leak through.

const errors = require("@utils/errors")
const glob = require("@utils/glob")
const runner = require("@tools/runner")
const suggest = require("@utils/suggest")
const types = require("@src/types")
const ui = require("@utils/ui")

const Tasks = {}

--- Lifecycle points that exist today.
Tasks.hooks = { "pre_build", "post_build", "pre_check", "pre_test" }

const SAFE_ARGUMENT = "^[%w%-%._/:=@%+]+$"

--- Quote one forwarded argument for the current shell.
function Tasks.quote(value: string): string
	if string.match(value, SAFE_ARGUMENT) ~= nil then
		return value
	end
	return `"{string.gsub(value, '"', '\\"')}"`
end

--- The command line of a task, with forwarded arguments appended.
function Tasks.commandLine(task: types.TaskConfig, extra: { string }?): string
	if extra == nil or #extra == 0 then
		return task.cmd
	end

	const parts: { string } = {}
	for _, value in extra do
		table.insert(parts, Tasks.quote(value))
	end

	return `{task.cmd} {table.concat(parts, " ")}`
end

--- Sorted task names, for error messages and `sherpa task --list`.
function Tasks.names(config: types.SherpaConfig): { string }
	const names: { string } = {}
	for name in config.tasks do
		table.insert(names, name)
	end
	table.sort(names)
	return names
end

--- Look a task up, failing with the list of known names.
function Tasks.get(config: types.SherpaConfig, name: string): types.TaskConfig
	const task = config.tasks[name]
	if task == nil then
		const available = Tasks.names(config)
		const suggestion = suggest.closest(name, available)
		local message = `task: unknown task "{name}"`
			.. if #available > 0
				then ` (available: {table.concat(available, ", ")})`
				else " (no [tasks] in sherpa.toml)"
		if suggestion then
			message ..= `\n\n  Did you mean '{suggestion}'?`
		end
		errors.usage(message)
	end
	return task :: types.TaskConfig
end

--- Task names for one lifecycle point, in declaration order.
function Tasks.hookNames(config: types.SherpaConfig, hook: string): { string }
	const hooks = config.hooks
	if hook == "pre_build" then
		return hooks.pre_build
	elseif hook == "post_build" then
		return hooks.post_build
	elseif hook == "pre_check" then
		return hooks.pre_check
	elseif hook == "pre_test" then
		return hooks.pre_test
	end
	return {}
end

--- Tasks whose `watch` globs match at least one of the changed files.
---
--- `changed` holds project-relative paths. Tasks without `watch` never run from the watcher.
function Tasks.matchingTasks(config: types.SherpaConfig, changed: { string }): { string }
	const result: { string } = {}

	for _, name in Tasks.names(config) do
		const task = config.tasks[name] :: types.TaskConfig
		if #task.watch > 0 then
			for _, relative in changed do
				if glob.matchesAny(task.watch, relative) then
					table.insert(result, name)
					break
				end
			end
		end
	end

	return result
end

--- Directories that must be watched for a task's globs to fire.
---
--- Nested prefixes collapse: `data/**` already covers `data/balance/*.json`.
function Tasks.watchRoots(config: types.SherpaConfig): { string }
	const candidates: { string } = {}
	const seen: { [string]: boolean } = {}

	for _, name in Tasks.names(config) do
		const task = config.tasks[name] :: types.TaskConfig
		for _, pattern in task.watch do
			const prefix = glob.staticPrefix(pattern)
			if prefix ~= "" and not seen[prefix] then
				seen[prefix] = true
				table.insert(candidates, prefix)
			end
		end
	end

	table.sort(candidates)

	const roots: { string } = {}
	for _, prefix in candidates do
		local covered = false
		for _, kept in roots do
			if string.sub(prefix, 1, #kept + 1) == kept .. "/" then
				covered = true
			end
		end
		if not covered then
			table.insert(roots, prefix)
		end
	end

	return roots
end

--- Run one task. Returns the exit code.
function Tasks.run(ctx: types.ProjectContext, name: string, extra: { string }?): number
	const task = Tasks.get(ctx.config, name)
	const command = Tasks.commandLine(task, extra)

	ui.info(`task {name}: {command}`)

	return runner.shellInherit(command, { cwd = ctx.root })
end

--- Run the tasks of a lifecycle point in order, stopping at the first failure.
function Tasks.runHook(ctx: types.ProjectContext, hook: string): number
	const names = Tasks.hookNames(ctx.config, hook)
	if #names == 0 then
		return 0
	end

	ui.info(`{hook}: {table.concat(names, ", ")}`)

	for _, name in names do
		const code = Tasks.run(ctx, name)
		if code ~= 0 then
			ui.error(`{hook}: task "{name}" exited with code {code}`)
			return code
		end
	end

	return 0
end

return table.freeze(Tasks)
