--!strict
-- `sherpa test [-- args]`: run tests through the configured runner.

local errors = require("@utils/errors")
local runner = require("@tools/runner")
local state = require("@core/state")
local sync = require("@commands/sync")
local tasks = require("@core/tasks")
local types = require("@src/types")
local ui = require("@utils/ui")

local Test = {}

--- Build the test runner argv.
function Test.command(typesConfig: types.TestConfig, entrypoint: string, extra: { string }): { string }
	local argv: { string }

	if typesConfig.runner == "lune" then
		argv = { "lune", "run", entrypoint }
	elseif typesConfig.runner == "lute" then
		argv = { "lute", entrypoint }
	else
		argv = { "rocale-cli", entrypoint }
	end

	for _, item in extra do
		table.insert(argv, item)
	end

	return argv
end

--- Run the tests. Returns the runner's exit code.
function Test.run(ctx: types.ProjectContext, extra: { string }): number
	state.ensureSynced(ctx, function(project)
		sync.run(project, { silent = true })
	end)

	local hookCode = tasks.runHook(ctx, "pre_test")
	if hookCode ~= 0 then
		return hookCode
	end

	local config = ctx.config.test
	if config == nil then
		errors.config(
			'[test] section is not configured. Example:\n\n[test]\nrunner = "lute"\nentrypoint = "tests/run.luau"'
		)
	end

	local testConfig = config :: types.TestConfig
	local argv = Test.command(testConfig, testConfig.entrypoint, extra)

	ui.info(`{table.concat(argv, " ")}`)

	local binary = runner.which(argv[1])
	if binary == nil then
		errors.tool(argv[1], "not found in PATH")
	end

	argv[1] = binary :: string
	return runner.runInherit(argv, { cwd = ctx.root })
end

return table.freeze(Test)
