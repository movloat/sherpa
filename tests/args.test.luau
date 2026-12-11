--!strict
local test = require("@std/test")
local args = require("@utils/args")

test.suite("args.parse", function(suite)
	suite:case("разбирает команду, позиционные и флаги", function(assert)
		local parsed = args.parse({ "build", "extra", "--dev", "--port=34872" })

		assert.eq(parsed.command, "build")
		assert.eq(parsed.positionals[1], "extra")
		assert.eq(args.isTrue(parsed, "dev"), true)
		assert.eq(args.number(parsed, "port"), 34872)
	end)

	suite:case("всё после -- уходит в passthrough", function(assert)
		local parsed = args.parse({ "test", "--", "--watch", "tests/init.luau" })

		assert.eq(parsed.command, "test")
		assert.eq(#parsed.positionals, 0)
		assert.eq(parsed.passthrough[1], "--watch")
		assert.eq(parsed.passthrough[2], "tests/init.luau")
	end)

	suite:case("флаги без значения считаются переключателями", function(assert)
		local parsed = args.parse({ "sync", "--force-rojo" })

		assert.eq(args.has(parsed, "force-rojo"), true)
		assert.eq(args.isTrue(parsed, "force-rojo"), true)
		assert.eq(args.value(parsed, "force-rojo"), nil)
	end)

	suite:case("--name=false выключает флаг", function(assert)
		local parsed = args.parse({ "build", "--dev=false" })

		assert.eq(args.has(parsed, "dev"), true)
		assert.eq(args.isTrue(parsed, "dev"), false)
	end)
end)

return true
