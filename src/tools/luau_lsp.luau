--!strict
-- luau-lsp calls: static analysis.

local errors = require("@utils/errors")
local fsExtra = require("@utils/fs_extra")
local runner = require("@tools/runner")
local types = require("@src/types")

local LuauLsp = {}

local function binary(): string
	local found = runner.which("luau-lsp")
	if found == nil then
		errors.tool("luau-lsp", "not found in PATH")
	end
	return found :: string
end

--- Whether luau-lsp is available.
function LuauLsp.available(): boolean
	return runner.which("luau-lsp") ~= nil
end

--- Build the `analyze` flags for the current runtime.
function LuauLsp.analyzeArgs(ctx: types.ProjectContext, paths: { string }): { string }
	local argv: { string } = { binary(), "analyze" }

	if ctx.config.project.runtime == "roblox" then
		table.insert(argv, "--platform=roblox")
		table.insert(argv, "--sourcemap=sourcemap.json")
		if fsExtra.isFile(ctx.globalTypesPath) then
			table.insert(argv, "--definitions=@roblox=.sherpa/globalTypes.d.luau")
		end
	else
		table.insert(argv, "--platform=standard")
	end

	table.insert(argv, "--ignore=**/*_packages/**")
	table.insert(argv, "--ignore=**/.lute/**")
	-- The Lune and Lute typedef stores live in the home directory, outside the project, but
	-- luau-lsp still analyses every file reachable through an alias and reports errors that
	-- come from the typedefs themselves rather than from the project.
	table.insert(argv, "--ignore=**/.lune/**")

	for _, item in paths do
		table.insert(argv, item)
	end

	return argv
end

--- Run the analysis. Returns the process result.
function LuauLsp.analyze(ctx: types.ProjectContext, paths: { string }): types.RunResult
	return runner.run(LuauLsp.analyzeArgs(ctx, paths), { cwd = ctx.root })
end

return table.freeze(LuauLsp)
