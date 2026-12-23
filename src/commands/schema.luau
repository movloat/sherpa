-- `sherpa schema`: print the `sherpa.toml` JSON Schema to stdout.

const schema = require("@core/schema")

const SchemaCommand = {}

function SchemaCommand.run(): number
	print(schema.json())
	return 0
end

return table.freeze(SchemaCommand)
