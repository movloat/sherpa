const test = require("@std/test")

const config = require("@core/config")
const errors = require("@utils/errors")
const helpers = require("@tests/helpers")
const suggest = require("@utils/suggest")
const tasks = require("@core/tasks")

test.suite("suggest", function(suite)
	suite:case("computes case-insensitive Levenshtein distance", function(assert)
		assert.eq(suggest.distance("build", "build"), 0)
		assert.eq(suggest.distance("BUILD", "build"), 0)
		assert.eq(suggest.distance("bld", "build"), 2)
		assert.eq(suggest.distance("buil", "build"), 1)
		assert.eq(suggest.distance("tset", "test"), 2)
	end)

	suite:case("finds the closest command or plugin", function(assert)
		const candidates = { "init", "sync", "build", "test", "help", "deploy" }
		assert.eq(suggest.closest("buil", candidates), "build")
		assert.eq(suggest.closest("bld", candidates), "build")
		assert.eq(suggest.closest("tset", candidates), "test")
		assert.eq(suggest.closest("depoy", candidates), "deploy")
		assert.eq(suggest.closest("zzzz", candidates), nil)
		assert.eq(suggest.closest("x", candidates), nil)
	end)

	suite:case("suggests the closest [tasks] name", function(assert)
		const parsed = config.parse(helpers.minimalConfig("lute", nil) .. [[

[tasks]
build = "echo build"
test = "echo test"
]])

		const ok, err = pcall(function()
			return tasks.get(parsed, "bld")
		end)
		assert.eq(ok, false)

		const message = errors.describe(err)
		assert.strContains(message, "unknown task")
		assert.strContains(message, "Did you mean 'build'?")
		assert.eq(tasks.get(parsed, "build").cmd, "echo build")
	end)

	suite:case("does not invent a suggestion for an unrelated task", function(assert)
		const parsed = config.parse(helpers.minimalConfig("lute", nil) .. '\n[tasks]\nbuild = "echo build"\n')
		const ok, err = pcall(function()
			return tasks.get(parsed, "zzzz")
		end)
		assert.eq(ok, false)
		assert.strNotContains(errors.describe(err), "Did you mean")
	end)
end)

return true
