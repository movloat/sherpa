-- Forwarding commands to rokit.

const errors = require("@utils/errors")
const runner = require("@tools/runner")

const Rokit = {}

--- Whether rokit is available.
function Rokit.available(): boolean
	return runner.which("rokit") ~= nil
end

const function binary(): string
	const found = runner.which("rokit")
	if found == nil then
		errors.tool("rokit", "not found in PATH")
	end
	return found :: string
end

--- Run `rokit <args...>` with inherited stdio and return the exit code.
function Rokit.runInherit(args: { string }, cwd: string): number
	const argv: { string } = { binary() }
	for _, item in args do
		table.insert(argv, item)
	end
	return runner.runInherit(argv, { cwd = cwd })
end

return table.freeze(Rokit)
