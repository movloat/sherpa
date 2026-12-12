--!strict
-- Lune calls: argv builders for run and build.
--
-- `lune build` in Lune 0.10.5 cannot bundle `require`: the standalone binary works for a
-- single-file entrypoint and fails at runtime ("require is not supported in this context")
-- as soon as the entrypoint pulls in another module. `sherpa build` warns about that instead of
-- pretending the output is portable.
--
-- The builders are pure and name the binary as `lune`; `Lune.ensure` is where a missing binary
-- turns into a sherpa error.

local errors = require("@utils/errors")
local runner = require("@tools/runner")

local Lune = {}

--- Whether Lune is available.
function Lune.available(): boolean
	return runner.which("lune") ~= nil
end

--- Fail with a typed error when Lune is missing.
function Lune.ensure()
	if not Lune.available() then
		errors.tool("lune", "not found in PATH")
	end
end

--- `lune run <entry> [args...]`
function Lune.runCommand(entry: string, extra: { string }?): { string }
	local argv: { string } = { "lune", "run", entry }
	for _, item in extra or {} do
		table.insert(argv, item)
	end
	return argv
end

--- `lune build <entry> -o <output>`
function Lune.buildCommand(entry: string, output: string): { string }
	return { "lune", "build", entry, "-o", output }
end

return table.freeze(Lune)
