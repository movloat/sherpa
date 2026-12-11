--!strict
-- Вызовы darklua: сборка `src/` в `.sherpa/dist`.

local errors = require("@utils/errors")
local runner = require("@tools/runner")
local types = require("@src/types")

local Darklua = {}

local function binary(): string
	local found = runner.which("darklua")
	if found == nil then
		errors.tool("darklua", "не найден в PATH")
	end
	return found :: string
end

--- Доступен ли darklua.
function Darklua.available(): boolean
	return runner.which("darklua") ~= nil
end

--- Путь к конфигу профиля относительно корня проекта.
function Darklua.configPath(profile: types.BuildProfile): string
	return `.sherpa/darklua.{profile}.json`
end

--- Обработать `src/` в `.sherpa/dist` выбранным профилем.
function Darklua.process(ctx: types.ProjectContext, profile: types.BuildProfile)
	runner.mustRun({
		binary(),
		"process",
		ctx.config.project.src,
		".sherpa/dist",
		"-c",
		Darklua.configPath(profile),
	}, { cwd = ctx.root }, `darklua ({profile})`)
end

return table.freeze(Darklua)
