--!strict
local test = require("@std/test")
local tomlWriter = require("@utils/toml_writer")

test.suite("toml_writer.encode", function(suite)
	suite:case(
		"сортирует скалярные ключи и завершает файл переводом строки",
		function(assert)
			local encoded = tomlWriter.encode({
				syntax = "Luau",
				column_width = 120,
				indent_type = "Tabs",
			})

			assert.eq(encoded, 'column_width = 120\nindent_type = "Tabs"\nsyntax = "Luau"\n')
		end
	)

	suite:case("пишет вложенные таблицы секциями", function(assert)
		local encoded = tomlWriter.encode({
			project = { name = "demo", runtime = "lute" },
		})

		assert.eq(encoded, '[project]\nname = "demo"\nruntime = "lute"\n')
	end)

	suite:case("экранирует строки", function(assert)
		local encoded = tomlWriter.encode({ value = 'a"b\\c\nd' })
		assert.eq(encoded, 'value = "a\\"b\\\\c\\nd"\n')
	end)

	suite:case("пишет массивы примитивов", function(assert)
		local encoded = tomlWriter.encode({ list = { "a", "b" } })
		assert.eq(encoded, 'list = ["a", "b"]\n')
	end)

	suite:case("детерминирован при повторном вызове", function(assert)
		local source = { b = 1, a = { z = true, y = false } }
		assert.eq(tomlWriter.encode(source), tomlWriter.encode(source))
	end)

	suite:case("экранирует ключи с точками", function(assert)
		local encoded = tomlWriter.encode({ ["a.b"] = 1 })
		assert.eq(encoded, '"a.b" = 1\n')
	end)
end)

return true
