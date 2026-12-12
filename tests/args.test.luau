--!strict
local test = require("@std/test")
local args = require("@utils/args")

test.suite("args.parse", function(suite)
	suite:case("parses command, positionals and flags", function(assert)
		local parsed = args.parse({ "build", "extra", "--dev", "--port=34872" })

		assert.eq(parsed.command, "build")
		assert.eq(parsed.positionals[1], "extra")
		assert.eq(args.isTrue(parsed, "dev"), true)
		assert.eq(args.number(parsed, "port"), 34872)
	end)

	suite:case("passes everything after -- to passthrough", function(assert)
		local parsed = args.parse({ "test", "--", "--watch", "tests/init.luau" })

		assert.eq(parsed.command, "test")
		assert.eq(#parsed.positionals, 0)
		assert.eq(parsed.passthrough[1], "--watch")
		assert.eq(parsed.passthrough[2], "tests/init.luau")
	end)

	suite:case("flags without a value are switches", function(assert)
		local parsed = args.parse({ "sync", "--force-rojo" })

		assert.eq(args.has(parsed, "force-rojo"), true)
		assert.eq(args.isTrue(parsed, "force-rojo"), true)
		assert.eq(args.value(parsed, "force-rojo"), nil)
	end)

	suite:case("--name=false disables the flag", function(assert)
		local parsed = args.parse({ "build", "--dev=false" })

		assert.eq(args.has(parsed, "dev"), true)
		assert.eq(args.isTrue(parsed, "dev"), false)
	end)

	suite:case("a value flag can be separated by a space", function(assert)
		local parsed = args.parse({ "init", "--runtime", "lute", "--yes" })

		assert.eq(parsed.command, "init")
		assert.eq(args.value(parsed, "runtime"), "lute")
		assert.eq(#parsed.positionals, 0)
	end)

	suite:case("a switch does not swallow the next token", function(assert)
		local parsed = args.parse({ "init", "demo", "--yes", "--preset", "lute-app" })

		assert.eq(parsed.positionals[1], "demo")
		assert.eq(args.value(parsed, "preset"), "lute-app")
		assert.eq(args.isTrue(parsed, "yes"), true)
	end)

	suite:case("a value flag never eats the next flag", function(assert)
		local parsed = args.parse({ "init", "--runtime", "--yes" })

		assert.eq(args.value(parsed, "runtime"), nil)
		assert.eq(args.isTrue(parsed, "runtime"), true)
		assert.eq(args.isTrue(parsed, "yes"), true)
	end)
end)

return true
