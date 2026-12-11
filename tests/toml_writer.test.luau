--!strict
local test = require("@std/test")
local tomlWriter = require("@utils/toml_writer")

test.suite("toml_writer.encode", function(suite)
	suite:case("sorts scalar keys and ends the file with a newline", function(assert)
		local encoded = tomlWriter.encode({
			syntax = "Luau",
			column_width = 120,
			indent_type = "Tabs",
		})

		assert.eq(encoded, 'column_width = 120\nindent_type = "Tabs"\nsyntax = "Luau"\n')
	end)

	suite:case("writes nested tables as sections", function(assert)
		local encoded = tomlWriter.encode({
			project = { name = "demo", runtime = "lute" },
		})

		assert.eq(encoded, '[project]\nname = "demo"\nruntime = "lute"\n')
	end)

	suite:case("escapes strings", function(assert)
		local encoded = tomlWriter.encode({ value = 'a"b\\c\nd' })
		assert.eq(encoded, 'value = "a\\"b\\\\c\\nd"\n')
	end)

	suite:case("writes arrays of primitives", function(assert)
		local encoded = tomlWriter.encode({ list = { "a", "b" } })
		assert.eq(encoded, 'list = ["a", "b"]\n')
	end)

	suite:case("is deterministic across repeated calls", function(assert)
		local source = { b = 1, a = { z = true, y = false } }
		assert.eq(tomlWriter.encode(source), tomlWriter.encode(source))
	end)

	suite:case("escapes keys containing dots", function(assert)
		local encoded = tomlWriter.encode({ ["a.b"] = 1 })
		assert.eq(encoded, '"a.b" = 1\n')
	end)
end)

return true
