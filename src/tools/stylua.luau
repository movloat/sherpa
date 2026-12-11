--!strict
-- Вызовы stylua: проверка форматирования.

local errors = require("@utils/errors")
local runner = require("@tools/runner")
local types = require("@src/types")

local Stylua = {}

local function binary(): string
	local found = runner.which("stylua")
	if found == nil then
		errors.tool("stylua", "не найден в PATH")
	end
	return found :: string
end

--- Доступен ли stylua.
function Stylua.available(): boolean
	return runner.which("stylua") ~= nil
end

--- Проверить форматирование указанных путей. Возвращает результат процесса.
function Stylua.check(ctx: types.ProjectContext, paths: { string }): types.RunResult
	local argv: { string } = { binary(), "--check" }
	for _, item in paths do
		table.insert(argv, item)
	end

	return runner.run(argv, { cwd = ctx.root })
end

return table.freeze(Stylua)
