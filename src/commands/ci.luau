--!strict
-- `sherpa ci`: strict fail-fast pipeline.

local build = require("@commands/build")
local check = require("@commands/check")
local context = require("@core/context")
local fsExtra = require("@utils/fs_extra")
local pesde = require("@tools/pesde")
local sync = require("@commands/sync")
local test = require("@commands/test")
local types = require("@src/types")
local ui = require("@utils/ui")

local Ci = {}

local function step(name: string, action: () -> number): number
	ui.header(`CI: {name}`)
	local code = action()
	if code ~= 0 then
		ui.error(`step "{name}" failed with code {code}`)
	end
	return code
end

--- Run the CI pipeline sequentially. Returns the exit code.
function Ci.run(ctx: types.ProjectContext): number
	if fsExtra.isFile(context.pathOf(ctx, "pesde.toml")) and pesde.available() then
		-- `--locked` only makes sense when a lockfile already exists (otherwise pesde complains).
		local locked = fsExtra.isFile(context.pathOf(ctx, "pesde.lock"))
		local args: { string } = if locked then { "install", "--locked" } else { "install" }
		local label = if locked then "pesde install --locked" else "pesde install"

		local code = step(label, function()
			return pesde.runInherit(args, ctx.root)
		end)
		if code ~= 0 then
			return code
		end
	end

	local syncCode = step("sync", function()
		sync.run(ctx, { silent = false })
		return 0
	end)
	if syncCode ~= 0 then
		return syncCode
	end

	local checkCode = step("check", function()
		return check.run(ctx)
	end)
	if checkCode ~= 0 then
		return checkCode
	end

	if ctx.config.test ~= nil then
		local testCode = step("test", function()
			return test.run(ctx, {})
		end)
		if testCode ~= 0 then
			return testCode
		end
	end

	local buildCode = step("build", function()
		local ok, result = pcall(function()
			return build.run(ctx, "prod")
		end)
		if not ok then
			ui.error(tostring(result))
			return 1
		end
		return result or 0
	end)

	return buildCode
end

return table.freeze(Ci)
