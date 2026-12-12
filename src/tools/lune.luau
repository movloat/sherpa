--!strict
-- Lune calls: argv builders for run and build.
--
-- `lune build` in Lune 0.10.5 cannot bundle `require`: the standalone binary works for a
-- single-file entrypoint and fails at runtime ("require is not supported in this context")
-- as soon as the entrypoint pulls in another module. sherpa still exposes the build, but
-- `sherpa build` warns about it instead of pretending the output is portable.

local errors = require("@utils/errors")
local runner = require("@tools/runner")

local Lune = {}

local function binary(): string
	local found = runner.which("lune")
	if found == nil then
		errors.tool("lune", "not found in PATH")
	end
	return found :: string
end

--- Whether Lune is available.
function Lune.available(): boolean
	return runner.which("lune") ~= nil
end

--- `lune run <entry> [args...]`
function Lune.runCommand(entry: string, extra: { string }?): { string }
	local argv: { string } = { binary(), "run", entry }
	for _, item in extra or {} do
		table.insert(argv, item)
	end
	return argv
end

--- `lune build <entry> -o <output>`
function Lune.buildCommand(entry: string, output: string): { string }
	return { binary(), "build", entry, "-o", output }
end

return table.freeze(Lune)
