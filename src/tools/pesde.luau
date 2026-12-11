--!strict
-- Forwarding commands to pesde (add / install / upgrade).

local errors = require("@utils/errors")
local runner = require("@tools/runner")

local Pesde = {}

--- Whether pesde is available.
function Pesde.available(): boolean
	return runner.which("pesde") ~= nil
end

local function binary(): string
	local found = runner.which("pesde")
	if found == nil then
		errors.tool("pesde", "not found in PATH")
	end
	return found :: string
end

--- Run `pesde <args...>` with inherited stdio and return the exit code.
function Pesde.runInherit(args: { string }, cwd: string): number
	local argv: { string } = { binary() }
	for _, item in args do
		table.insert(argv, item)
	end
	return runner.runInherit(argv, { cwd = cwd })
end

return table.freeze(Pesde)
