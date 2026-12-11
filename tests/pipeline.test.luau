--!strict
local test = require("@std/test")
local path = require("@std/path")

local jsonx = require("@utils/jsonx")
local pipeline = require("@core/pipeline")
local testCommand = require("@commands/test")
local fsExtra = require("@utils/fs_extra")
local helpers = require("@tests/helpers")

local function asTable(value: any): { [string]: any }
	return value :: { [string]: any }
end

local ROBLOX_CONFIG = [[
[project]
name = "pipeline"
runtime = "roblox"
target = "game"
]]

test.suite("pipeline", function(suite)
	suite:case("refreshBuildProject переписывает пути в dist", function(assert)
		local ctx = helpers.project("pipeline-refresh", ROBLOX_CONFIG)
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

		local written = fsExtra.readFile(ctx.buildProjectPath)
		assert.that(written ~= nil)
		local decoded = asTable(jsonx.decode(written :: string))
		local tree = asTable(decoded.tree)
		local replicated = asTable(tree.ReplicatedStorage)

		assert.eq(asTable(replicated.Shared)["$path"], "dist/shared")
		helpers.cleanup(ctx.root)
	end)
end)

test.suite("test command", function(suite)
	suite:case("lute: запускает entrypoint как скрипт", function(assert)
		local argv = testCommand.command({ runner = "lute", entrypoint = "tests/run.luau" }, "tests/run.luau", {
			"--watch",
		})
		assert.eq(table.concat(argv, " "), "lute tests/run.luau --watch")
	end)

	suite:case("lune: добавляет run", function(assert)
		local argv = testCommand.command({ runner = "lune", entrypoint = "tests/init.luau" }, "tests/init.luau", {})
		assert.eq(table.concat(argv, " "), "lune run tests/init.luau")
	end)

	suite:case("rocale: использует rocale-cli", function(assert)
		local argv = testCommand.command({ runner = "rocale", entrypoint = "tests/init.luau" }, "tests/init.luau", {})
		assert.eq(table.concat(argv, " "), "rocale-cli tests/init.luau")
	end)
end)

return true
