--!strict
-- `[tasks]`, `[hooks]`, `[build.profiles.*]` and external subcommands.
local test = require("@std/test")
local path = require("@std/path")

local config = require("@core/config")
local errors = require("@utils/errors")
local external = require("@core/external")
local fsExtra = require("@utils/fs_extra")
local helpers = require("@tests/helpers")
local runner = require("@tools/runner")
local tasks = require("@core/tasks")
local types = require("@src/types")

local function parseOrFail(text: string): types.SherpaConfig
	return config.parse(text)
end

local function expectConfigError(text: string): string
	local ok, err = pcall(config.parse, text)
	if ok then
		return ""
	end
	local message = errors.describe(err)
	return message
end

test.suite("config.tasks", function(suite)
	suite:case("accepts the string and the table form", function(assert)
		local parsed = parseOrFail(helpers.minimalConfig("lute", nil) .. [[

[tasks]
assets = "asphalt sync"
gen = { cmd = "lute run scripts/gen.luau", watch = ["data/**/*.json"] }
]])
		local assets = parsed.tasks.assets :: types.TaskConfig
		local gen = parsed.tasks.gen :: types.TaskConfig

		assert.eq(assets.cmd, "asphalt sync")
		assert.eq(#assets.watch, 0)
		assert.eq(gen.cmd, "lute run scripts/gen.luau")
		assert.eq(gen.watch[1], "data/**/*.json")
	end)

	suite:case("rejects an empty command", function(assert)
		assert.strContains(
			expectConfigError(helpers.minimalConfig("lute", nil) .. '\n[tasks]\nempty = "  "\n'),
			"empty"
		)
	end)

	suite:case("rejects a task without a command", function(assert)
		local message = expectConfigError(helpers.minimalConfig("lute", nil) .. "\n[tasks.bad]\nwatch = []\n")
		assert.strContains(message, "tasks.bad.cmd")
	end)

	suite:case("rejects an unusable task name", function(assert)
		local message = expectConfigError(helpers.minimalConfig("lute", nil) .. '\n[tasks]\n"a b" = "echo"\n')
		assert.strContains(message, "tasks")
	end)
end)

test.suite("config.hooks", function(suite)
	suite:case("reads the hook lists", function(assert)
		local parsed = parseOrFail(helpers.minimalConfig("lute", nil) .. [[

[tasks]
gen = "echo gen"

[hooks]
pre_build = ["gen"]
pre_check = ["gen"]
]])
		assert.eq(parsed.hooks.pre_build[1], "gen")
		assert.eq(parsed.hooks.pre_check[1], "gen")
		assert.eq(#parsed.hooks.post_build, 0)
	end)

	suite:case("rejects an unknown hook", function(assert)
		local message = expectConfigError(helpers.minimalConfig("lute", nil) .. "\n[hooks]\npre_everything = []\n")
		assert.strContains(message, "unknown hook")
	end)

	suite:case("rejects a hook that names a missing task", function(assert)
		local message = expectConfigError(helpers.minimalConfig("lute", nil) .. '\n[hooks]\npre_build = ["nope"]\n')
		assert.strContains(message, "unknown task")
		assert.strContains(message, "nope")
	end)
end)

test.suite("config.profiles", function(suite)
	suite:case("keeps dev and prod as built-in profiles", function(assert)
		local parsed = parseOrFail(helpers.minimalConfig("roblox", "game") .. [[

[build.prod]
minify = false
output = "build/prod.rbxl"

[build.profiles.staging]
output = "build/staging.rbxl"
]])
		assert.eq(parsed.build.dev.sourcemap, true)
		assert.eq(parsed.build.prod.minify, false)
		assert.eq(parsed.build.prod.output, "build/prod.rbxl")

		local staging = parsed.build.profiles.staging :: types.BuildProfileConfig
		-- Inherits prod, so it keeps its flags but takes the new output.
		assert.eq(staging.minify, false)
		assert.eq(staging.output, "build/staging.rbxl")
	end)

	suite:case("merges define over the parent profile", function(assert)
		local parsed = parseOrFail(helpers.minimalConfig("roblox", "game") .. [[

[build.prod]
define = { DEV = false, ANALYTICS = true }

[build.profiles.demo]
define = { ANALYTICS = false, DEMO = true }
]])
		local demo = parsed.build.profiles.demo :: types.BuildProfileConfig
		assert.eq(demo.define.DEV, false)
		assert.eq(demo.define.ANALYTICS, false)
		assert.eq(demo.define.DEMO, true)
	end)

	suite:case("supports inheritance between named profiles", function(assert)
		local parsed = parseOrFail(helpers.minimalConfig("roblox", "game") .. [[

[build.profiles.base]
minify = false
inline_constants = false

[build.profiles.child]
inherits = "base"
define = { CHILD = true }
]])
		local child = parsed.build.profiles.child :: types.BuildProfileConfig
		assert.eq(child.minify, false)
		assert.eq(child.define.CHILD, true)
	end)

	suite:case("rejects an unknown parent", function(assert)
		local message =
			expectConfigError(helpers.minimalConfig("lute", nil) .. '\n[build.profiles.x]\ninherits = "nope"\n')
		assert.strContains(message, "unknown profile")
	end)

	suite:case("rejects an inheritance cycle", function(assert)
		local message = expectConfigError(helpers.minimalConfig("lute", nil) .. [[

[build.profiles.a]
inherits = "b"

[build.profiles.b]
inherits = "a"
]])
		assert.strContains(message, "cycle")
	end)

	suite:case("rejects a reserved profile name", function(assert)
		local message =
			expectConfigError(helpers.minimalConfig("lute", nil) .. "\n[build.profiles.prod]\nminify = false\n")
		assert.strContains(message, "profiles.prod")
	end)

	suite:case("lists and resolves profile names", function(assert)
		local parsed = parseOrFail(helpers.minimalConfig("lute", nil) .. "\n[build.profiles.staging]\nminify = false\n")
		local names = config.profileNames(parsed)

		assert.eq(names[1], "dev")
		assert.eq(names[2], "prod")
		assert.eq(names[3], "staging")
		assert.eq(config.hasProfile(parsed, "staging"), true)
		assert.eq(config.hasProfile(parsed, "nope"), false)
		assert.eq(config.buildProfile(parsed, "dev") ~= nil, true)
	end)
end)

test.suite("tasks.commandLine", function(suite)
	suite:case("leaves the command alone without forwarded arguments", function(assert)
		assert.eq(tasks.commandLine({ cmd = "echo hi", watch = {} }, nil), "echo hi")
		assert.eq(tasks.commandLine({ cmd = "echo hi", watch = {} }, {}), "echo hi")
	end)

	suite:case("appends forwarded arguments, quoting when needed", function(assert)
		assert.eq(tasks.commandLine({ cmd = "echo", watch = {} }, { "--flag", "value" }), "echo --flag value")
		assert.eq(tasks.commandLine({ cmd = "echo", watch = {} }, { "two words" }), 'echo "two words"')
		assert.eq(tasks.commandLine({ cmd = "echo", watch = {} }, { 'a"b' }), 'echo "a\\"b"')
	end)
end)

test.suite("tasks.watch", function(suite)
	suite:case("finds the tasks whose globs match the changed files", function(assert)
		local parsed = parseOrFail(helpers.minimalConfig("lute", nil) .. [[

[tasks]
gen = { cmd = "echo gen", watch = ["data/**/*.json"] }
assets = { cmd = "echo assets", watch = ["assets/*.png"] }
plain = "echo plain"
]])
		assert.eq(#tasks.matchingTasks(parsed, { "src/main.luau" }), 0)
		assert.eq(tasks.matchingTasks(parsed, { "data/a.json" })[1], "gen")
		assert.eq(tasks.matchingTasks(parsed, { "data/x/y/a.json" })[1], "gen")
		assert.eq(tasks.matchingTasks(parsed, { "assets/logo.png" })[1], "assets")
	end)

	suite:case("collects the directories that have to be watched", function(assert)
		local parsed = parseOrFail(helpers.minimalConfig("lute", nil) .. [[

[tasks]
gen = { cmd = "echo gen", watch = ["data/**/*.json", "data/balance/*.json"] }
types = { cmd = "echo types", watch = ["schema/*.json"] }
]])
		local roots = tasks.watchRoots(parsed)
		assert.eq(#roots, 2)
		assert.eq(roots[1], "data")
		assert.eq(roots[2], "schema")
	end)
end)

test.suite("tasks.names", function(suite)
	suite:case("sorts the task names", function(assert)
		local parsed = parseOrFail(helpers.minimalConfig("lute", nil) .. '\n[tasks]\nzeta = "echo"\nalpha = "echo"\n')
		local names = tasks.names(parsed)
		assert.eq(names[1], "alpha")
		assert.eq(names[2], "zeta")
	end)
end)

test.suite("runner.shellArgv", function(suite)
	suite:case("wraps the command for cmd.exe on Windows", function(assert)
		local argv = runner.shellArgv("asphalt sync", true)
		assert.eq(argv[#argv], "asphalt sync")
		assert.eq(argv[#argv - 1], "/c")
		assert.strContains(argv[1], "cmd")
	end)

	suite:case("wraps the command for sh elsewhere", function(assert)
		local argv = runner.shellArgv("asphalt sync", false)
		assert.eq(argv[1], "sh")
		assert.eq(argv[2], "-c")
		assert.eq(argv[3], "asphalt sync")
	end)
end)

test.suite("external", function(suite)
	suite:case("builds the candidate names per platform", function(assert)
		local windows = external.candidates("deploy", true)
		assert.eq(windows[1], "sherpa-deploy.exe")
		assert.eq(windows[5], "sherpa-deploy")

		local unix = external.candidates("deploy", false)
		assert.eq(#unix, 1)
		assert.eq(unix[1], "sherpa-deploy")
	end)

	suite:case("finds a plugin in an explicit directory", function(assert)
		local root = helpers.sandbox("external-locate")
		fsExtra.writeFile(path.format(path.join(root, "sherpa-hello")), "#!/bin/sh\necho hi\n")

		local found = external.locateIn(root, "hello")
		assert.eq(found ~= nil, true)
		assert.eq(external.locateIn(root, "missing"), nil)

		helpers.cleanup(root)
	end)

	suite:case("discovers plugins and ignores other files", function(assert)
		local root = helpers.sandbox("external-discover")
		fsExtra.writeFile(path.format(path.join(root, "sherpa-hello")), "")
		fsExtra.writeFile(path.format(path.join(root, "sherpa-deploy.exe")), "")
		fsExtra.writeFile(path.format(path.join(root, "sherpa")), "")
		fsExtra.writeFile(path.format(path.join(root, "other-tool")), "")

		local found = external.discover({ root })
		local names: { string } = {}
		for _, plugin in found do
			table.insert(names, plugin.name)
		end

		assert.eq(table.find(names, "hello") ~= nil, true)
		assert.eq(table.find(names, "deploy") ~= nil, true)
		assert.eq(table.find(names, "sherpa"), nil)
		assert.eq(table.find(names, "other-tool"), nil)

		helpers.cleanup(root)
	end)
end)

return true
