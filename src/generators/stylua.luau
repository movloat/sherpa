-- Generator for `stylua.toml`: defaults + `[tool_options.stylua]`.

const tomlWriter = require("@utils/toml_writer")
const types = require("@src/types")

const Stylua = {}

--- Default formatting settings.
Stylua.defaults = {
	syntax = "Luau",
	column_width = 120,
	line_endings = "Unix",
	indent_type = "Tabs",
	indent_width = 4,
	quote_style = "AutoPreferDouble",
	call_parentheses = "Always",
	collapse_simple_statement = "Never",
} :: { [string]: types.TomlValue }

const OVERRIDE_KEYS = {
	"column_width",
	"line_endings",
	"indent_type",
	"indent_width",
	"quote_style",
	"call_parentheses",
	"collapse_simple_statement",
}

--- Generate the contents of `stylua.toml`.
function Stylua.generate(ctx: types.ProjectContext): string
	const values: { [string]: types.TomlValue } = {}

	for key, value in Stylua.defaults do
		values[key] = value :: types.TomlValue
	end

	const overrides = ctx.config.tools.stylua
	if overrides then
		const source = overrides :: { [string]: any }
		for _, key in OVERRIDE_KEYS do
			const value = source[key]
			if type(value) == "string" or type(value) == "number" or type(value) == "boolean" then
				values[key] = value :: types.TomlValue
			end
		end
	end

	return tomlWriter.encode(values)
end

return table.freeze(Stylua)
