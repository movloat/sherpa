--!strict
local test = require("@std/test")

local config = require("@core/config")
local errors = require("@utils/errors")
local helpers = require("@tests/helpers")
local types = require("@src/types")

local function parseOrFail(text: string)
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

test.suite("config.parse", function(suite)
	suite:case("fills in defaults", function(assert)
		local parsed = parseOrFail(helpers.minimalConfig("lute", nil))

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
		local parsed = parseOrFail(helpers.minimalConfig("roblox", nil))
		assert.eq(parsed.project.target, "game")
	end)

	suite:case("strips the leading @ from aliases", function(assert)
		local parsed = parseOrFail(helpers.minimalConfig("roblox", nil) .. [[
[aliases]
"@shared" = "src/shared"
shared2 = "src/shared2"
]])
		assert.eq(parsed.aliases.shared, "src/shared")
		assert.eq(parsed.aliases["@shared"], nil)
		assert.eq(parsed.aliases.shared2, "src/shared2")
	end)

	suite:case("reads tools.stylua and tools.rojo", function(assert)
		local parsed = parseOrFail(helpers.minimalConfig("lute", nil) .. [[
[tools.stylua]
column_width = 100
indent_type = "Spaces"

[tools.rojo]
port = 40000
]])
		local styluaOptions = parsed.tools.stylua :: types.StyluaOptions
		assert.eq(styluaOptions.column_width, 100)
		assert.eq(styluaOptions.indent_type, "Spaces")
		assert.eq(config.rojoPort(parsed), 40000)
	end)

	suite:case("reads the test section", function(assert)
		local parsed = parseOrFail(helpers.minimalConfig("lute", nil) .. [[
[test]
runner = "lute"
entrypoint = "tests/init.luau"
]])
		local testConfig = parsed.test :: types.TestConfig
		assert.eq(testConfig.runner, "lute")
		assert.eq(testConfig.entrypoint, "tests/init.luau")
	end)

	suite:case("errors on an unknown runtime", function(assert)
		local message = expectConfigError([[
[project]
name = "x"
runtime = "fancy"
]])
		assert.strContains(message, "runtime")
	end)

	suite:case("errors on an incompatible runtime/target pair", function(assert)
		local message = expectConfigError([[
[project]
name = "x"
runtime = "lune"
target = "game"
]])
		assert.strContains(message, "game")
	end)

	suite:case("errors on an empty project.name", function(assert)
		local message = expectConfigError([[
[project]
name = ""
runtime = "lute"
]])
		assert.strContains(message, "project.name")
	end)

	suite:case("trims whitespace and line endings from project.name", function(assert)
		local parsed = config.parse([[
[project]
name = "  demo\n"
runtime = "lute"
]])
		assert.eq(parsed.project.name, "demo")
	end)

	suite:case("errors on a newline inside project.name", function(assert)
		local message = expectConfigError([[
[project]
name = "de\nmo"
runtime = "lute"
]])
		assert.strContains(message, "project.name")
	end)

	suite:case("errors without a project section", function(assert)
		local message = expectConfigError('[aliases]\nfoo = "bar"\n')
		assert.strContains(message, "project")
	end)
end)

test.suite("config.entry", function(suite)
	suite:case("defaults to src/main.luau for lune and lute", function(assert)
		assert.eq(parseOrFail(helpers.minimalConfig("lute", nil)).project.entry, "src/main.luau")
		assert.eq(parseOrFail(helpers.minimalConfig("lune", nil)).project.entry, "src/main.luau")
	end)

	suite:case("defaults to src/main.server.luau for roblox", function(assert)
		assert.eq(parseOrFail(helpers.minimalConfig("roblox", "game")).project.entry, "src/main.server.luau")
	end)

	suite:case("accepts a custom entrypoint", function(assert)
		local parsed = parseOrFail(helpers.minimalConfig("lute", nil) .. 'entry = "src/cli.luau"\n')
		assert.eq(parsed.project.entry, "src/cli.luau")
	end)

	suite:case("rejects an absolute entrypoint", function(assert)
		local message = expectConfigError(helpers.minimalConfig("lute", nil) .. 'entry = "/etc/passwd"\n')
		assert.strContains(message, "project.entry")
	end)

	suite:case("reads the new editor and check switches", function(assert)
		local parsed = parseOrFail(helpers.minimalConfig("lute", nil) .. [[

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

return true
