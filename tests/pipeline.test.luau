const test = require("@std/test")
const path = require("@std/path")

const jsonx = require("@utils/jsonx")
const pipeline = require("@core/pipeline")
const testCommand = require("@commands/test")
const fsExtra = require("@utils/fs_extra")
const helpers = require("@tests/helpers")

const function asTable(value: any): { [string]: any }
	return value :: { [string]: any }
end

const ROBLOX_CONFIG = [[
[project]
name = "pipeline"
runtime = "roblox"
target = "game"
]]

test.suite("pipeline", function(suite)
	suite:case("refreshBuildProject rewrites paths into dist", function(assert)
		const ctx = helpers.project("pipeline-refresh", ROBLOX_CONFIG)
		fsExtra.writeFile(
			path.format(path.join(ctx.root, "default.project.json")),
			jsonx.encodePretty({
				name = "pipeline",
				tree = {
					["$className"] = "DataModel",
					ReplicatedStorage = {
						["$className"] = "ReplicatedStorage",
						Shared = { ["$path"] = "src/shared" },
					},
				},
			})
		)

		pipeline.refreshBuildProject(ctx)

		const written = fsExtra.readFile(ctx.buildProjectPath)
		assert.that(written ~= nil)
		const decoded = asTable(jsonx.decode(written :: string))
		const tree = asTable(decoded.tree)
		const replicated = asTable(tree.ReplicatedStorage)

		assert.eq(asTable(replicated.Shared)["$path"], "dist/shared")
		helpers.cleanup(ctx.root)
	end)
end)

test.suite("test command", function(suite)
	suite:case("lute: runs the entrypoint as a script", function(assert)
		const argv = testCommand.command({ runner = "lute", entrypoint = "tests/run.luau" }, "tests/run.luau", {
			"--watch",
		})
		assert.eq(table.concat(argv, " "), "lute tests/run.luau --watch")
	end)

	suite:case("lune: adds run", function(assert)
		const argv = testCommand.command({ runner = "lune", entrypoint = "tests/init.luau" }, "tests/init.luau", {})
		assert.eq(table.concat(argv, " "), "lune run tests/init.luau")
	end)

	suite:case("rocale: uses rocale-cli", function(assert)
		const argv = testCommand.command({ runner = "rocale", entrypoint = "tests/init.luau" }, "tests/init.luau", {}, {
			universe_id = 123,
			place_id = 456,
			load_project = "default.project.json",
			timeout = 300,
			lua_globals = { DEBUG = true, MODE = "test" },
			verbose = true,
		})
		assert.eq(
			table.concat(argv, " "),
			"rocale-cli run --script tests/init.luau --universeId 123 --placeId 456 --load.project default.project.json --timeout 300 --lua.globals DEBUG=true,MODE=test --verbose"
		)
	end)

	suite:case("rocale: forwards extra arguments after the configured options", function(assert)
		const argv = testCommand.command(
			{ runner = "rocale", entrypoint = "tests/run.luau" },
			"tests/run.luau",
			{ "--apiKey", "secret" },
			{ universe_id = 1, place_id = 2 }
		)
		assert.eq(
			table.concat(argv, " "),
			"rocale-cli run --script tests/run.luau --universeId 1 --placeId 2 --apiKey secret"
		)
	end)
end)

return true
