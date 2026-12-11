--!strict
local test = require("@std/test")
local jsonc = require("@utils/jsonc")

local function asTable(value: any): { [string]: any }
	return value :: { [string]: any }
end

test.suite("jsonc.parse", function(suite)
	suite:case("вырезает однострочные комментарии", function(assert)
		local parsed = asTable(jsonc.parse([[{
  // комментарий
  "a": 1
}]]))
		assert.eq(parsed.a, 1)
	end)

	suite:case("вырезает блочные комментарии", function(assert)
		local parsed = asTable(jsonc.parse([[{
  /* многострочный
     комментарий */
  "a": true
}]]))
		assert.eq(parsed.a, true)
	end)

	suite:case("не трогает // и /* */ внутри строк", function(assert)
		local parsed = asTable(jsonc.parse([[{
  "url": "http://example.com/a/*b*/"
}]]))
		assert.eq(parsed.url, "http://example.com/a/*b*/")
	end)

	suite:case("удаляет висячие запятые", function(assert)
		local parsed = asTable(jsonc.parse([[{
  "a": [1, 2, 3,],
  "b": {"c": 1,},
}]]))
		assert.eq(parsed.a[3], 3)
		assert.eq(asTable(parsed.b).c, 1)
	end)

	suite:case("возвращает nil на пустом вводе", function(assert)
		assert.eq(jsonc.parse("   \n  "), nil)
	end)
end)

test.suite("jsonc.patchTopLevel", function(suite)
	suite:case(
		"обновляет существующий ключ, сохраняя комментарии",
		function(assert)
			local source = [[{
  // важный комментарий
  "luau-lsp.sourcemap.enabled": false,
  "editor.tabSize": 2
}]]

			local patched = jsonc.patchTopLevel(source, {
				["luau-lsp.sourcemap.enabled"] = true,
			})

			assert.strContains(patched, "// важный комментарий")
			assert.strContains(patched, '"luau-lsp.sourcemap.enabled": true')
			assert.strContains(patched, '"editor.tabSize": 2')

			local parsed = asTable(jsonc.parse(patched))
			assert.eq(parsed["luau-lsp.sourcemap.enabled"], true)
		end
	)

	suite:case("добавляет новый ключ в конец объекта", function(assert)
		local source = [[{
  "a": 1
}]]

		local patched = jsonc.patchTopLevel(source, { b = { nested = "x" } })
		local parsed = asTable(jsonc.parse(patched))
		assert.eq(parsed.a, 1)
		assert.eq(asTable(parsed.b).nested, "x")
	end)

	suite:case("создаёт объект из пустого файла", function(assert)
		local patched = jsonc.patchTopLevel("", { enabled = true })
		local parsed = asTable(jsonc.parse(patched))
		assert.eq(parsed.enabled, true)
	end)

	suite:case(
		"не ломает JSON при вставке после блочного комментария",
		function(assert)
			local source = [[{
  /* блок */
  "a": [1, 2]
}]]

			local patched = jsonc.patchTopLevel(source, { b = false })
			local parsed = asTable(jsonc.parse(patched))
			assert.eq(parsed.b, false)
			assert.eq(parsed.a[2], 2)
		end
	)
end)

return true
