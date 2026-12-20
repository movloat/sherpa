-- Forwarding commands to pesde (add / install / update / remove).

const errors = require("@utils/errors")
const runner = require("@tools/runner")

const Pesde = {}

--- Whether pesde is available.
function Pesde.available(): boolean
	return runner.which("pesde") ~= nil
end

const function binary(): string
	const found = runner.which("pesde")
	if found == nil then
		errors.tool("pesde", "not found in PATH")
	end
	return found :: string
end

--- Run `pesde <args...>` with inherited stdio and return the exit code.
function Pesde.runInherit(args: { string }, cwd: string): number
	const argv: { string } = { binary() }
	for _, item in args do
		table.insert(argv, item)
	end
	return runner.runInherit(argv, { cwd = cwd })
end

return table.freeze(Pesde)
