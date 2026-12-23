const test = require("@std/test")

const jsonx = require("@utils/jsonx")
const schema = require("@core/schema")
const vscode = require("@editors/vscode")

const function asTable(value: any): { [string]: any }
	return value :: { [string]: any }
end

test.suite("schema", function(suite)
	suite:case("covers every sherpa.toml section", function(assert)
		const document = schema.document()
		assert.eq(document["$schema"], "http://json-schema.org/draft-07/schema#")
		assert.eq(document.type, "object")
		assert.eq(document.required[1], "project")

		const properties = asTable(document.properties)
		for _, name in
			{
				"project",
				"aliases",
				"editor",
				"build",
				"check",
				"tasks",
				"hooks",
				"test",
				"tools",
				"tool_options",
				"packages",
				"plugins",
			}
		do
			assert.eq(properties[name] ~= nil, true, `missing schema section {name}`)
		end

		const definitions = asTable(document.definitions)
		for _, name in
			{
				"project",
				"editor",
				"buildProfile",
				"styluaOptions",
				"darkluaOptions",
				"rojoOptions",
				"rocaleOptions",
				"toolSpec",
				"dependencySpec",
			}
		do
			assert.eq(definitions[name] ~= nil, true, `missing schema definition {name}`)
		end
	end)

	suite:case("describes the enums and conditional constraints", function(assert)
		const document = schema.document()
		const definitions = asTable(document.definitions)
		const project = asTable(definitions.project)
		const projectProperties = asTable(project.properties)

		assert.eq(table.concat(asTable(projectProperties.runtime).enum, ","), "roblox,lune,lute")
		assert.eq(table.concat(asTable(projectProperties.target).enum, ","), "game,plugin,package,general")
		assert.eq(
			table.concat(asTable(asTable(definitions.editor).properties).type.enum, ","),
			"vscode,zed,neovim,none"
		)

		const rocale = asTable(definitions.rocaleOptions)
		assert.eq(#rocale.allOf, 3)
		assert.eq(rocale.required[1], "universe_id")
		assert.eq(rocale.required[2], "place_id")

		const tools = asTable(asTable(document.properties).tools)
		assert.eq(tools.additionalProperties["$ref"], "#/definitions/toolSpec")
	end)

	suite:case("is deterministic JSON with a trailing newline", function(assert)
		const encoded = schema.json()
		const decoded = asTable(jsonx.decode(encoded))
		assert.eq(decoded.title, "sherpa.toml")
		assert.eq(encoded, schema.json())
		assert.eq(string.sub(schema.generate(), -1), "\n")
	end)

	suite:case("merges Even Better TOML associations without losing user entries", function(assert)
		const existing = [[{
  "editor.tabSize": 2,
  "evenBetterToml.schema.associations": {
    ".*other\\.toml": "schemas/other.json"
  }
}]]
		const merged = vscode.schemaAssociations(existing)

		assert.eq(merged[".*sherpa\\.toml"], ".sherpa/sherpa.schema.json")
		assert.eq(merged[".*other\\.toml"], "schemas/other.json")
		assert.eq(vscode.schemaAssociations("")[".*sherpa\\.toml"], ".sherpa/sherpa.schema.json")
	end)

	suite:case("recommends the Even Better TOML extension", function(assert)
		assert.eq(table.find(vscode.recommendedExtensions("roblox"), "tamasfe.even-better-toml") ~= nil, true)
		assert.eq(table.find(vscode.recommendedExtensions("lune"), "tamasfe.even-better-toml") ~= nil, true)
		assert.eq(table.find(vscode.recommendedExtensions("lute"), "tamasfe.even-better-toml") ~= nil, true)
	end)
end)

return true
