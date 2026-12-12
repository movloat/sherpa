--!strict
-- Lute calls: argv builders for check, lint, run and compile.
--
-- The builders are pure: they name the binary as `lute` and let the caller's `PATH` resolve it, so
-- they can be unit tested on a machine without Lute installed. `Lute.ensure` is the one place that
-- turns a missing binary into a sherpa error.

local errors = require("@utils/errors")
local runner = require("@tools/runner")

local Lute = {}

--- Whether Lute is available.
function Lute.available(): boolean
	return runner.which("lute") ~= nil
end

--- Fail with a typed error when Lute is missing.
function Lute.ensure()
	if not Lute.available() then
		errors.tool("lute", "not found in PATH")
	end
end

--- `lute check <paths...>`
function Lute.checkCommand(paths: { string }): { string }
	local argv: { string } = { "lute", "check" }
	for _, item in paths do
		table.insert(argv, item)
	end
	return argv
end

--- `lute lint <paths...>`
function Lute.lintCommand(paths: { string }): { string }
	local argv: { string } = { "lute", "lint" }
	for _, item in paths do
		table.insert(argv, item)
	end
	return argv
end

--- `lute run <entry> [args...]`
function Lute.runCommand(entry: string, extra: { string }?): { string }
	local argv: { string } = { "lute", "run", entry }
	for _, item in extra or {} do
		table.insert(argv, item)
	end
	return argv
end

--- `lute compile <entry> --output <output>`
function Lute.compileCommand(entry: string, output: string): { string }
	return { "lute", "compile", entry, "--output", output }
end

return table.freeze(Lute)
