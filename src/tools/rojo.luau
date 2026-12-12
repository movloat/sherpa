--!strict
-- Rojo calls: sourcemap, build, serve.

local errors = require("@utils/errors")
local runner = require("@tools/runner")
local types = require("@src/types")

local Rojo = {}

local function binary(): string
	local found = runner.which("rojo")
	if found == nil then
		errors.tool("rojo", "not found in PATH")
	end
	return found :: string
end

--- Whether rojo is available.
function Rojo.available(): boolean
	return runner.which("rojo") ~= nil
end

--- Generate `sourcemap.json` in the project root.
function Rojo.sourcemap(ctx: types.ProjectContext)
	runner.mustRun(
		{ binary(), "sourcemap", "default.project.json", "-o", "sourcemap.json" },
		{ cwd = ctx.root },
		"rojo sourcemap"
	)
end

--- Build `.rbxl`/`.rbxm` from `build.project.json`.
function Rojo.build(ctx: types.ProjectContext, output: string)
	runner.mustRun({ binary(), "build", ".sherpa/build.project.json", "-o", output }, { cwd = ctx.root }, "rojo build")
end

--- Start the dev server (inherit, blocks the calling thread). Serves the dev `dist-dev` tree,
--- so a concurrent `sherpa build` writing `.sherpa/dist` does not disturb it.
function Rojo.serve(ctx: types.ProjectContext, port: number): number
	return runner.runInherit(
		{ binary(), "serve", ".sherpa/dev.project.json", "--port", tostring(port) },
		{ cwd = ctx.root }
	)
end

return table.freeze(Rojo)
