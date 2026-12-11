--!strict
-- Проброс команд в pesde (add / install / upgrade).

local errors = require("@utils/errors")
local runner = require("@tools/runner")

local Pesde = {}

--- Доступен ли pesde.
function Pesde.available(): boolean
	return runner.which("pesde") ~= nil
end

local function binary(): string
	local found = runner.which("pesde")
	if found == nil then
		errors.tool("pesde", "не найден в PATH")
	end
	return found :: string
end

--- Запустить `pesde <args...>` с наследованием stdio и вернуть код возврата.
function Pesde.runInherit(args: { string }, cwd: string): number
	local argv: { string } = { binary() }
	for _, item in args do
		table.insert(argv, item)
	end
	return runner.runInherit(argv, { cwd = cwd })
end

return table.freeze(Pesde)
