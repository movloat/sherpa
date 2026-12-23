const test = require("@std/test")
const jsonc = require("@utils/jsonc")

const function asTable(value: any): { [string]: any }
	return value :: { [string]: any }
end

test.suite("jsonc.parse", function(suite)
	suite:case("strips single-line comments", function(assert)
		const parsed = asTable(jsonc.parse([[{
  // comment
  "a": 1
}]]))
		assert.eq(parsed.a, 1)
	end)

	suite:case("strips block comments", function(assert)
		const parsed = asTable(jsonc.parse([[{
  /* multiline
     comment */
  "a": true
}]]))
		assert.eq(parsed.a, true)
	end)

	suite:case("leaves // and /* */ inside strings alone", function(assert)
		const parsed = asTable(jsonc.parse([[{
  "url": "http://example.com/a/*b*/"
}]]))
		assert.eq(parsed.url, "http://example.com/a/*b*/")
	end)

	suite:case("removes trailing commas", function(assert)
		const parsed = asTable(jsonc.parse([[{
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
		const source = [[{
  // important comment
  "luau-lsp.sourcemap.enabled": false,
  "editor.tabSize": 2
}]]

		const patched = jsonc.patchTopLevel(source, {
			["luau-lsp.sourcemap.enabled"] = true,
		})

		assert.strContains(patched, "// important comment")
		assert.strContains(patched, '"luau-lsp.sourcemap.enabled": true')
		assert.strContains(patched, '"editor.tabSize": 2')

		const parsed = asTable(jsonc.parse(patched))
		assert.eq(parsed["luau-lsp.sourcemap.enabled"], true)
	end)

	suite:case("adds a new key to the end of the object", function(assert)
		const source = [[{
  "a": 1
}]]

		const patched = jsonc.patchTopLevel(source, { b = { nested = "x" } })
		const parsed = asTable(jsonc.parse(patched))
		assert.eq(parsed.a, 1)
		assert.eq(asTable(parsed.b).nested, "x")
	end)

	suite:case("creates an object from an empty file", function(assert)
		const patched = jsonc.patchTopLevel("", { enabled = true })
		const parsed = asTable(jsonc.parse(patched))
		assert.eq(parsed.enabled, true)
	end)

	suite:case("does not break JSON when inserting after a block comment", function(assert)
		const source = [[{
  /* block */
  "a": [1, 2]
}]]

		const patched = jsonc.patchTopLevel(source, { b = false })
		const parsed = asTable(jsonc.parse(patched))
		assert.eq(parsed.b, false)
		assert.eq(parsed.a[2], 2)
	end)

	suite:case("keeps offsets valid when replacing a value and inserting new keys together", function(assert)
		const source = [[{
  // keep this comment
  "a": 1,
  "nested": {"old": "value"}
}]]
		const updates: { [string]: any } = {
			nested = { old = "replaced", added = "value" },
			b = true,
			c = { nested = false },
		}
		const patched = jsonc.patchTopLevel(source, updates)
		const parsed = asTable(jsonc.parse(patched))

		assert.strContains(patched, "// keep this comment")
		assert.eq(parsed.a, 1)
		assert.eq(asTable(parsed.nested).old, "replaced")
		assert.eq(asTable(parsed.nested).added, "value")
		assert.eq(parsed.b, true)
		assert.eq(asTable(parsed.c).nested, false)
	end)
end)

return true
