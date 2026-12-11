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
end)

return true
