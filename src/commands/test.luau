-- `sherpa test [-- args]`: run tests through the configured runner.

const errors = require("@utils/errors")
const runner = require("@tools/runner")
const state = require("@core/state")
const sync = require("@commands/sync")
const tasks = require("@core/tasks")
const types = require("@src/types")
const ui = require("@utils/ui")

const Test = {}

--- Command line for the log, with the value of `--apiKey` hidden.
const function displayCommand(argv: { string }): string
	const parts: { string } = {}
	local redactNext = false
	for _, item in argv do
		if redactNext then
			table.insert(parts, "***")
			redactNext = false
		else
			table.insert(parts, item)
			if item == "--apiKey" then
				redactNext = true
			end
		end
	end
	return table.concat(parts, " ")
end

const function appendRocaleOptions(argv: { string }, options: types.RocaleOptions)
	if options.universe_id ~= nil then
		table.insert(argv, "--universeId")
		table.insert(argv, string.format("%d", options.universe_id))
	end
	if options.place_id ~= nil then
		table.insert(argv, "--placeId")
		table.insert(argv, string.format("%d", options.place_id))
	end
	if options.load_project ~= nil then
		table.insert(argv, "--load.project")
		table.insert(argv, options.load_project)
	elseif options.load_place ~= nil then
		table.insert(argv, "--load.place")
		table.insert(argv, options.load_place)
	elseif options.load_version ~= nil then
		table.insert(argv, "--load.version")
		table.insert(argv, string.format("%d", options.load_version))
	end
	if options.output ~= nil then
		table.insert(argv, "--output")
		table.insert(argv, options.output)
	end
	if options.timeout ~= nil then
		table.insert(argv, "--timeout")
		table.insert(argv, tostring(options.timeout))
	end
	if options.poll_interval ~= nil then
		table.insert(argv, "--pollInterval")
		table.insert(argv, tostring(options.poll_interval))
	end

	const globals = options.lua_globals
	if globals ~= nil and next(globals) ~= nil then
		const keys: { string } = {}
		for key in globals do
			table.insert(keys, key)
		end
		table.sort(keys)

		const parts: { string } = {}
		for _, key in keys do
			table.insert(parts, `{key}={tostring(globals[key])}`)
		end
		table.insert(argv, "--lua.globals")
		table.insert(argv, table.concat(parts, ","))
	end

	if options.binary_output ~= nil then
		table.insert(argv, "--binaryOutput")
		table.insert(argv, options.binary_output)
	end
	if options.verbose then
		table.insert(argv, "--verbose")
	end
end

--- Build the test runner argv.
function Test.command(
	typesConfig: types.TestConfig,
	entrypoint: string,
	extra: { string },
	rocaleOptions: types.RocaleOptions?
): { string }
	local argv: { string }

	if typesConfig.runner == "lune" then
		argv = { "lune", "run", entrypoint }
	elseif typesConfig.runner == "lute" then
		argv = { "lute", entrypoint }
	else
		-- rocale-cli is an Open Cloud runner: it needs the `run` subcommand, the entry script
		-- flag and the target universe/place/API key. The project settings come from
		-- `[tool_options.rocale]`; the API key comes from ROBLOX_API_KEY (or an extra `--apiKey`).
		argv = { "rocale-cli", "run", "--script", entrypoint }
		if rocaleOptions then
			appendRocaleOptions(argv, rocaleOptions)
		end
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

	const hookCode = tasks.runHook(ctx, "pre_test")
	if hookCode ~= 0 then
		return hookCode
	end

	const config = ctx.config.test
	if config == nil then
		errors.config(
			'[test] section is not configured. Example:\n\n[test]\nrunner = "lute"\nentrypoint = "tests/run.luau"'
		)
	end

	const testConfig = config :: types.TestConfig
	const rocale = ctx.config.tools.rocale
	if testConfig.runner == "rocale" then
		if rocale == nil or rocale.universe_id == nil or rocale.place_id == nil then
			errors.config(
				'[test].runner = "rocale" requires [tool_options.rocale] with universe_id and place_id. Example:\n\n[tool_options.rocale]\nuniverse_id = 123\nplace_id = 456'
			)
		end
	end

	const argv = Test.command(testConfig, testConfig.entrypoint, extra, rocale)

	ui.info(displayCommand(argv))

	const binary = runner.which(argv[1])
	if binary == nil then
		errors.tool(argv[1], "not found in PATH")
	end

	argv[1] = binary :: string
	return runner.runInherit(argv, { cwd = ctx.root })
end

return table.freeze(Test)
