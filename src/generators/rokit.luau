--!strict
-- Generator for `rokit.toml`: without a project manifest, rokit shims cannot find the tools.

local tomlWriter = require("@utils/toml_writer")
local toolchain = require("@src/toolchain")

local Rokit = {}

--- Generate `rokit.toml` with tool pins.
function Rokit.generate(): string
	local tools: { [string]: string } = {}
	for name, pin in toolchain.tools do
		tools[name] = pin
	end

	return "# Project tools. Managed by rokit: https://github.com/rojo-rbx/rokit\n"
		.. "# Versions are chosen by sherpa; override them deliberately.\n\n"
		.. tomlWriter.encode({ tools = tools })
end

return table.freeze(Rokit)
