--!strict
-- Lute calls: argv builders for check, lint, run and compile.

local errors = require("@utils/errors")
local runner = require("@tools/runner")

local Lute = {}

local function binary(): string
	local found = runner.which("lute")
	if found == nil then
		errors.tool("lute", "not found in PATH")
	end
	return found :: string
end

--- Whether Lute is available.
function Lute.available(): boolean
	return runner.which("lute") ~= nil
end

--- `lute check <paths...>`
function Lute.checkCommand(paths: { string }): { string }
	local argv: { string } = { binary(), "check" }
	for _, item in paths do
		table.insert(argv, item)
	end
	return argv
end

--- `lute lint <paths...>`
function Lute.lintCommand(paths: { string }): { string }
	local argv: { string } = { binary(), "lint" }
	for _, item in paths do
		table.insert(argv, item)
	end
	return argv
end

--- `lute run <entry> [args...]`
function Lute.runCommand(entry: string, extra: { string }?): { string }
	local argv: { string } = { binary(), "run", entry }
	for _, item in extra or {} do
		table.insert(argv, item)
	end
	return argv
end

--- `lute compile <entry> --output <output>`
function Lute.compileCommand(entry: string, output: string): { string }
	return { binary(), "compile", entry, "--output", output }
end

return table.freeze(Lute)
