--!strict
-- Glob matching used by `[tasks].<name>.watch`.
local test = require("@std/test")

local glob = require("@utils/glob")

test.suite("glob.matches", function(suite)
	suite:case("matches a simple basename pattern", function(assert)
		assert.eq(glob.matches("*.json", "data.json"), true)
		assert.eq(glob.matches("*.json", "data/a.json"), false)
		assert.eq(glob.matches("*.json", "data.json.bak"), false)
	end)

	suite:case("matches one directory level", function(assert)
		assert.eq(glob.matches("src/*.luau", "src/main.luau"), true)
		assert.eq(glob.matches("src/*.luau", "src/nested/main.luau"), false)
		assert.eq(glob.matches("data/*.json", "data/a.json"), true)
	end)

	suite:case("double star spans any number of segments", function(assert)
		assert.eq(glob.matches("data/**/*.json", "data/a.json"), true)
		assert.eq(glob.matches("data/**/*.json", "data/x/a.json"), true)
		assert.eq(glob.matches("data/**/*.json", "data/x/y/z/a.json"), true)
		assert.eq(glob.matches("data/**/*.json", "data/x/y/a.luau"), false)
		assert.eq(glob.matches("**/*.luau", "src/deep/main.luau"), true)
		assert.eq(glob.matches("**/*.luau", "main.luau"), true)
	end)

	suite:case("question mark matches exactly one character", function(assert)
		assert.eq(glob.matches("v?.luau", "v1.luau"), true)
		assert.eq(glob.matches("v?.luau", "v12.luau"), false)
	end)

	suite:case("normalizes backslashes and ./", function(assert)
		assert.eq(glob.matches("src/**/*.luau", "src\\shared\\a.luau"), true)
		assert.eq(glob.matches("./data/**/*.json", "data/a.json"), true)
	end)

	suite:case("treats pattern magic characters literally", function(assert)
		assert.eq(glob.matches("a+b.luau", "a+b.luau"), true)
		assert.eq(glob.matches("a(1).luau", "a(1).luau"), true)
		assert.eq(glob.matches("a(1).luau", "a1.luau"), false)
	end)

	suite:case("matchesAny tries every pattern", function(assert)
		assert.eq(glob.matchesAny({ "src/**/*.luau", "data/*.json" }, "data/a.json"), true)
		assert.eq(glob.matchesAny({ "src/**/*.luau" }, "data/a.json"), false)
		assert.eq(glob.matchesAny({}, "data/a.json"), false)
	end)
end)

test.suite("glob.staticPrefix", function(suite)
	suite:case("returns the directory before the first wildcard", function(assert)
		assert.eq(glob.staticPrefix("data/**/*.json"), "data")
		assert.eq(glob.staticPrefix("data/balance/*.json"), "data/balance")
		assert.eq(glob.staticPrefix("*.json"), "")
		assert.eq(glob.staticPrefix("src/**.luau"), "src")
	end)
end)

return true
