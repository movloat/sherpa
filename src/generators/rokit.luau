--!strict
-- Генератор `rokit.toml`: без манифеста проекта rokit-шимы не находят инструменты.

local tomlWriter = require("@utils/toml_writer")
local toolchain = require("@src/toolchain")

local Rokit = {}

--- Сгенерировать `rokit.toml` с пинами инструментов.
function Rokit.generate(): string
	local tools: { [string]: string } = {}
	for name, pin in toolchain.tools do
		tools[name] = pin
	end

	return "# Инструменты проекта. Управляется rokit: https://github.com/rojo-rbx/rokit\n"
		.. "# Версии подобраны sherpa; переопределяйте осознанно.\n\n"
		.. tomlWriter.encode({ tools = tools })
end

return table.freeze(Rokit)
