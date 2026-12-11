--!strict
-- stylua calls: format checking.

local errors = require("@utils/errors")
local runner = require("@tools/runner")
local types = require("@src/types")

local Stylua = {}

local function binary(): string
	local found = runner.which("stylua")
	if found == nil then
		errors.tool("stylua", "not found in PATH")
	end
	return found :: string
end

--- Whether stylua is available.
function Stylua.available(): boolean
	return runner.which("stylua") ~= nil
end

--- Check formatting of the given paths. Returns the process result.
function Stylua.check(ctx: types.ProjectContext, paths: { string }): types.RunResult
	local argv: { string } = { binary(), "--check" }
	for _, item in paths do
		table.insert(argv, item)
	end

	return runner.run(argv, { cwd = ctx.root })
end

return table.freeze(Stylua)
