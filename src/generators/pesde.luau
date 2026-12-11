--!strict
-- Генератор `pesde.toml`: минимальный манифест, который принимает pesde 0.7.
--
-- pesde требует имя в формате `scope/name`, поэтому для нового проекта берём
-- `<name>/<name>` и оставляем комментарий: разработчик заменит scope на свой.

local tomlWriter = require("@utils/toml_writer")
local types = require("@src/types")

local Pesde = {}

--- Среда pesde для таргета sherpa.
function Pesde.environment(config: types.SherpaConfig): string
	local runtime = config.project.runtime

	if runtime == "roblox" then
		return "roblox"
	elseif runtime == "lune" then
		return "lune"
	end

	-- Lute исполняет обычный Luau
	return "luau"
end

--- Сгенерировать `pesde.toml` для проекта.
function Pesde.generate(config: types.SherpaConfig): string
	local name = config.project.name
	local target: { [string]: types.TomlValue } = { environment = Pesde.environment(config) }

	if config.project.target == "package" then
		target.lib = "src/init.luau"
	elseif config.project.runtime == "lune" or config.project.runtime == "lute" then
		target.bin = "src/main.luau"
	end

	return "# scope/name: замените scope на свой, если планируете публиковать пакет.\n"
		.. tomlWriter.encode({
			name = `{name}/{name}`,
			version = "0.1.0",
			target = target,
		})
end

return table.freeze(Pesde)
