--!strict
local test = require("@std/test")
local jsonc = require("@utils/jsonc")

local function asTable(value: any): { [string]: any }
	return value :: { [string]: any }
end

test.suite("jsonc.parse", function(suite)
	suite:case("strips single-line comments", function(assert)
		local parsed = asTable(jsonc.parse([[{
  // comment
  "a": 1
}]]))
		assert.eq(parsed.a, 1)
	end)

	suite:case("strips block comments", function(assert)
		local parsed = asTable(jsonc.parse([[{
  /* multiline
     comment */
  "a": true
}]]))
		assert.eq(parsed.a, true)
	end)

	suite:case("leaves // and /* */ inside strings alone", function(assert)
		local parsed = asTable(jsonc.parse([[{
  "url": "http://example.com/a/*b*/"
}]]))
		assert.eq(parsed.url, "http://example.com/a/*b*/")
	end)

	suite:case("removes trailing commas", function(assert)
		local parsed = asTable(jsonc.parse([[{
  "a": [1, 2, 3,],
  "b": {"c": 1,},
}]]))
		assert.eq(parsed.a[3], 3)
		assert.eq(asTable(parsed.b).c, 1)
	end)

	suite:case("returns nil for empty input", function(assert)
		assert.eq(jsonc.parse("   \n  "), nil)
	end)
end)

test.suite("jsonc.patchTopLevel", function(suite)
	suite:case("updates an existing key and keeps comments", function(assert)
		local source = [[{
  // important comment
  "luau-lsp.sourcemap.enabled": false,
  "editor.tabSize": 2
}]]

		local patched = jsonc.patchTopLevel(source, {
			["luau-lsp.sourcemap.enabled"] = true,
		})

		assert.strContains(patched, "// important comment")
		assert.strContains(patched, '"luau-lsp.sourcemap.enabled": true')
		assert.strContains(patched, '"editor.tabSize": 2')

		local parsed = asTable(jsonc.parse(patched))
		assert.eq(parsed["luau-lsp.sourcemap.enabled"], true)
	end)

	suite:case("adds a new key to the end of the object", function(assert)
		local source = [[{
  "a": 1
}]]

		local patched = jsonc.patchTopLevel(source, { b = { nested = "x" } })
		local parsed = asTable(jsonc.parse(patched))
		assert.eq(parsed.a, 1)
		assert.eq(asTable(parsed.b).nested, "x")
	end)

	suite:case("creates an object from an empty file", function(assert)
		local patched = jsonc.patchTopLevel("", { enabled = true })
		local parsed = asTable(jsonc.parse(patched))
		assert.eq(parsed.enabled, true)
	end)

	suite:case("does not break JSON when inserting after a block comment", function(assert)
		local source = [[{
  /* block */
  "a": [1, 2]
}]]

		local patched = jsonc.patchTopLevel(source, { b = false })
		local parsed = asTable(jsonc.parse(patched))
		assert.eq(parsed.b, false)
		assert.eq(parsed.a[2], 2)
	end)
end)

return true
