const test = require("@std/test")

const config = require("@core/config")
const errors = require("@utils/errors")
const helpers = require("@tests/helpers")
const types = require("@src/types")

const function parseOrFail(text: string)
	return config.parse(text)
end

const function expectConfigError(text: string): string
	const ok, err = pcall(config.parse, text)
	if ok then
		return ""
	end
	const message = errors.describe(err)
	return message
end

test.suite("config.parse", function(suite)
	suite:case("fills in defaults", function(assert)
		const parsed = parseOrFail(helpers.minimalConfig("lute", nil))

		assert.eq(parsed.project.name, "demo")
		assert.eq(parsed.project.runtime, "lute")
		assert.eq(parsed.project.target, "general")
		assert.eq(parsed.project.src, "src")
		assert.eq(parsed.editor.type, "none")
		assert.eq(parsed.editor.nesting, true)
		assert.eq(parsed.build.dev.sourcemap, true)
		assert.eq(parsed.build.prod.minify, true)
		assert.eq(parsed.build.prod.inline_constants, true)
		assert.eq(parsed.check.strict, true)
		assert.eq(parsed.check.format, true)
		assert.eq(config.rojoPort(parsed), 34872)
		assert.eq(parsed.test, nil)
	end)

	suite:case("default target for roblox is game", function(assert)
		const parsed = parseOrFail(helpers.minimalConfig("roblox", nil))
		assert.eq(parsed.project.target, "game")
	end)

	suite:case("strips the leading @ from aliases", function(assert)
		const parsed = parseOrFail(helpers.minimalConfig("roblox", nil) .. [[
[aliases]
"@shared" = "src/shared"
shared2 = "src/shared2"
]])
		assert.eq(parsed.aliases.shared, "src/shared")
		assert.eq(parsed.aliases["@shared"], nil)
		assert.eq(parsed.aliases.shared2, "src/shared2")
	end)

	suite:case("reads tools.stylua and tools.rojo", function(assert)
		const parsed = parseOrFail(helpers.minimalConfig("lute", nil) .. [[
[tools.stylua]
column_width = 100
indent_type = "Spaces"

[tools.rojo]
port = 40000
]])
		const styluaOptions = parsed.tools.stylua :: types.StyluaOptions
		assert.eq(styluaOptions.column_width, 100)
		assert.eq(styluaOptions.indent_type, "Spaces")
		assert.eq(config.rojoPort(parsed), 40000)
	end)

	suite:case("reads the test section", function(assert)
		const parsed = parseOrFail(helpers.minimalConfig("lute", nil) .. [[
[test]
runner = "lute"
entrypoint = "tests/init.luau"
]])
		const testConfig = parsed.test :: types.TestConfig
		assert.eq(testConfig.runner, "lute")
		assert.eq(testConfig.entrypoint, "tests/init.luau")
	end)

	suite:case("errors on an unknown runtime", function(assert)
		const message = expectConfigError([[
[project]
name = "x"
runtime = "fancy"
]])
		assert.strContains(message, "runtime")
	end)

	suite:case("errors on an incompatible runtime/target pair", function(assert)
		const message = expectConfigError([[
[project]
name = "x"
runtime = "lune"
target = "game"
]])
		assert.strContains(message, "game")
	end)

	suite:case("errors on an empty project.name", function(assert)
		const message = expectConfigError([[
[project]
name = ""
runtime = "lute"
]])
		assert.strContains(message, "project.name")
	end)

	suite:case("trims whitespace and line endings from project.name", function(assert)
		const parsed = config.parse([[
[project]
name = "  demo\n"
runtime = "lute"
]])
		assert.eq(parsed.project.name, "demo")
	end)

	suite:case("errors on a newline inside project.name", function(assert)
		const message = expectConfigError([[
[project]
name = "de\nmo"
runtime = "lute"
]])
		assert.strContains(message, "project.name")
	end)

	suite:case("errors without a project section", function(assert)
		const message = expectConfigError('[aliases]\nfoo = "bar"\n')
		assert.strContains(message, "project")
	end)
end)

test.suite("config.entry", function(suite)
	suite:case("defaults to src/main.luau for lune and lute", function(assert)
		assert.eq(parseOrFail(helpers.minimalConfig("lute", nil)).project.entry, "src/main.luau")
		assert.eq(parseOrFail(helpers.minimalConfig("lune", nil)).project.entry, "src/main.luau")
	end)

	suite:case("defaults to src/init.luau for packages", function(assert)
		assert.eq(parseOrFail(helpers.minimalConfig("lute", "package")).project.entry, "src/init.luau")
		assert.eq(parseOrFail(helpers.minimalConfig("lune", "package")).project.entry, "src/init.luau")
	end)

	suite:case("defaults to src/main.server.luau for roblox", function(assert)
		assert.eq(parseOrFail(helpers.minimalConfig("roblox", "game")).project.entry, "src/main.server.luau")
	end)

	suite:case("accepts a custom entrypoint", function(assert)
		const parsed = parseOrFail(helpers.minimalConfig("lute", nil) .. 'entry = "src/cli.luau"\n')
		assert.eq(parsed.project.entry, "src/cli.luau")
	end)

	suite:case("rejects an absolute entrypoint", function(assert)
		const message = expectConfigError(helpers.minimalConfig("lute", nil) .. 'entry = "/etc/passwd"\n')
		assert.strContains(message, "project.entry")
	end)

	suite:case("reads the new editor and check switches", function(assert)
		const parsed = parseOrFail(helpers.minimalConfig("lute", nil) .. [[

[editor]
type = "vscode"
tasks = false

[check]
lute = false
]])
		assert.eq(parsed.editor.tasks, false)
		assert.eq(parsed.editor.extensions, true)
		assert.eq(parsed.check.lute, false)
	end)
end)

test.suite("config.rocale", function(suite)
	const ROCALE_CONFIG = helpers.minimalConfig("roblox", "game")
		.. [[

[test]
runner = "rocale"
entrypoint = "tests/run.luau"

[tools.rocale]
universe_id = 123
place_id = 456
load_project = "default.project.json"
output = "build/test.rbxl"
timeout = 120
poll_interval = 3
lua_globals = { DEBUG = true, MODE = "test" }
binary_output = "build/output.bin"
verbose = true
]]

	suite:case("parses the rocale launch settings", function(assert)
		const parsed = parseOrFail(ROCALE_CONFIG)
		const rocale = parsed.tools.rocale :: types.RocaleOptions

		assert.eq(rocale.universe_id, 123)
		assert.eq(rocale.place_id, 456)
		assert.eq(rocale.load_project, "default.project.json")
		assert.eq(rocale.output, "build/test.rbxl")
		assert.eq(rocale.timeout, 120)
		assert.eq(rocale.poll_interval, 3)
		assert.eq((rocale.lua_globals :: { [string]: types.TomlScalar }).DEBUG, true)
		assert.eq(rocale.binary_output, "build/output.bin")
		assert.eq(rocale.verbose, true)
	end)

	suite:case("accepts an empty [tools.rocale] skeleton", function(assert)
		const text = helpers.minimalConfig("roblox", "game")
			.. [[

[test]
runner = "rocale"
entrypoint = "tests/run.luau"

[tools.rocale]
]]
		const parsed = parseOrFail(text)
		assert.eq(parsed.tools.rocale ~= nil, true)
	end)

	suite:case("rejects [tools.rocale] without the rocale test runner", function(assert)
		const message = expectConfigError(helpers.minimalConfig("roblox", "game") .. [[

[tools.rocale]
universe_id = 1
place_id = 2
]])
		assert.strContains(message, "tools.rocale")
		assert.strContains(message, "runner")
	end)

	suite:case("requires [tools.rocale] for the rocale test runner", function(assert)
		const message = expectConfigError(helpers.minimalConfig("roblox", "game") .. [[

[test]
runner = "rocale"
entrypoint = "tests/run.luau"
]])
		assert.strContains(message, "tools.rocale")
	end)

	suite:case("allows rocale only for the roblox runtime", function(assert)
		const message = expectConfigError(helpers.minimalConfig("lute", nil) .. [[

[test]
runner = "rocale"
entrypoint = "tests/run.luau"

[tools.rocale]
universe_id = 1
place_id = 2
]])
		assert.strContains(message, "roblox")
	end)

	suite:case("rejects more than one load option", function(assert)
		const message = expectConfigError(helpers.minimalConfig("roblox", "game") .. [[

[test]
runner = "rocale"
entrypoint = "tests/run.luau"

[tools.rocale]
load_project = "default.project.json"
load_place = "place.rbxl"
]])
		assert.strContains(message, "load_project")
	end)

	suite:case("rejects invalid IDs and timeouts", function(assert)
		assert.strContains(
			expectConfigError(helpers.minimalConfig("roblox", "game") .. [[

[test]
runner = "rocale"
entrypoint = "tests/run.luau"

[tools.rocale]
universe_id = 0
place_id = 2
]]),
			"universe_id"
		)
		assert.strContains(
			expectConfigError(helpers.minimalConfig("roblox", "game") .. [[

[test]
runner = "rocale"
entrypoint = "tests/run.luau"

[tools.rocale]
timeout = -1
]]),
			"timeout"
		)
	end)
end)

test.suite("config.plugins", function(suite)
	suite:case("preserves raw [plugins.<name>] tables", function(assert)
		const parsed = parseOrFail(helpers.minimalConfig("roblox", "game") .. [[

[plugins.deploy]
universe_id = 123
place_id = 456
channel = "production"
flags = { beta = true }
]])
		const deploy = parsed.plugins.deploy :: { [string]: types.TomlValue }
		assert.eq(deploy.universe_id, 123)
		assert.eq(deploy.place_id, 456)
		assert.eq(deploy.channel, "production")
		assert.eq((deploy.flags :: { [string]: types.TomlValue }).beta, true)
	end)

	suite:case("rejects a non-table plugin block", function(assert)
		const message = expectConfigError(helpers.minimalConfig("lute", nil) .. [[

[plugins]
deploy = "not a table"
]])
		assert.strContains(message, "plugins.deploy")
	end)
end)

test.suite("config.tools", function(suite)
	suite:case("reads explicit [tools] pins and [tool_options.*] overrides", function(assert)
		const parsed = parseOrFail(helpers.minimalConfig("lute", nil) .. [[

[tools]
stylua = "JohnnyMorganz/stylua@2.6.0"
custom = "acme/custom@1.2.3"

[tool_options.stylua]
column_width = 90

[tool_options.rojo]
port = 41000
]])
		const pins = parsed.toolPins :: types.ToolPins
		assert.eq(pins.stylua, "JohnnyMorganz/stylua@2.6.0")
		assert.eq(pins.custom, "acme/custom@1.2.3")
		assert.eq((parsed.tools.stylua :: types.StyluaOptions).column_width, 90)
		assert.eq(config.rojoPort(parsed), 41000)
	end)

	suite:case("accepts an empty [tools] section as an explicit empty pin list", function(assert)
		const parsed = parseOrFail(helpers.minimalConfig("lute", nil) .. "\n[tools]\n")
		assert.eq(parsed.toolPins ~= nil, true)
		assert.eq(next(parsed.toolPins :: types.ToolPins), nil)
	end)

	suite:case("keeps legacy [tools.<option>] tables as tool options", function(assert)
		const parsed = parseOrFail(helpers.minimalConfig("lute", nil) .. [[

[tools.stylua]
column_width = 80
]])
		assert.eq(parsed.toolPins, nil)
		assert.eq((parsed.tools.stylua :: types.StyluaOptions).column_width, 80)
	end)

	suite:case("accepts [tool_options.rocale] for the rocale runner", function(assert)
		const parsed = parseOrFail(helpers.minimalConfig("roblox", "game") .. [[

[test]
runner = "rocale"
entrypoint = "tests/run.luau"

[tool_options.rocale]
universe_id = 123
place_id = 456
]])
		const rocale = parsed.tools.rocale :: types.RocaleOptions
		assert.eq(rocale.universe_id, 123)
		assert.eq(rocale.place_id, 456)
	end)

	suite:case("rejects non-string tool pins", function(assert)
		const message = expectConfigError(helpers.minimalConfig("lute", nil) .. "\n[tools]\ncustom = 123\n")
		assert.strContains(message, "tools.custom")
	end)

	suite:case("rejects versionless tool pins", function(assert)
		const message =
			expectConfigError(helpers.minimalConfig("lute", nil) .. '\n[tools]\nstylua = "JohnnyMorganz/stylua"\n')
		assert.strContains(message, "exact version")
	end)
end)

test.suite("config.packages", function(suite)
	suite:case("reads nested dependency categories and indices", function(assert)
		const parsed = parseOrFail(helpers.minimalConfig("roblox", "game") .. [[

[packages.dependencies]
signal = { name = "acme/signal", version = "^1.0.0" }

[packages.dev_dependencies]
testkit = { name = "acme/testkit", version = "^2.0.0" }

[packages.indices]
acme = "https://github.com/acme/pesde-index"
]])
		const packages = parsed.packages :: types.PackagesConfig
		assert.eq((packages.dependencies.signal :: types.DependencySpec).name, "acme/signal")
		assert.eq((packages.dev_dependencies.testkit :: types.DependencySpec).version, "^2.0.0")
		assert.eq(packages.indices.acme, "https://github.com/acme/pesde-index")
	end)

	suite:case("accepts flat package aliases as regular dependencies", function(assert)
		const parsed = parseOrFail(helpers.minimalConfig("lute", nil) .. [[

[packages]
signal = { name = "acme/signal", version = "^1.0.0" }
]])
		const packages = parsed.packages :: types.PackagesConfig
		assert.eq((packages.dependencies.signal :: types.DependencySpec).name, "acme/signal")
	end)

	suite:case("leaves [packages] nil when the block is absent", function(assert)
		const parsed = parseOrFail(helpers.minimalConfig("lute", nil))
		assert.eq(parsed.packages, nil)
	end)

	suite:case("rejects a string dependency specifier", function(assert)
		const message = expectConfigError(helpers.minimalConfig("lute", nil) .. [[

[packages.dependencies]
signal = "^1.0.0"
]])
		assert.strContains(message, "packages.dependencies.signal")
	end)
end)

return true
