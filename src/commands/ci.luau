-- `sherpa ci`: strict fail-fast pipeline.

const build = require("@commands/build")
const check = require("@commands/check")
const context = require("@core/context")
const fsExtra = require("@utils/fs_extra")
const pesde = require("@tools/pesde")
const sync = require("@commands/sync")
const test = require("@commands/test")
const types = require("@src/types")
const ui = require("@utils/ui")

const Ci = {}

const function step(name: string, action: () -> number): number
	ui.header(`CI: {name}`)
	const code = action()
	if code ~= 0 then
		ui.error(`step "{name}" failed with code {code}`)
	end
	return code
end

--- Run the CI pipeline sequentially. Returns the exit code.
function Ci.run(ctx: types.ProjectContext): number
	if fsExtra.isFile(context.pathOf(ctx, "pesde.toml")) and pesde.available() then
		-- `--locked` only makes sense when a lockfile already exists (otherwise pesde complains).
		const locked = fsExtra.isFile(context.pathOf(ctx, "pesde.lock"))
		const args: { string } = if locked then { "install", "--locked" } else { "install" }
		const label = if locked then "pesde install --locked" else "pesde install"

		const code = step(label, function()
			return pesde.runInherit(args, ctx.root)
		end)
		if code ~= 0 then
			return code
		end
	end

	const syncCode = step("sync", function()
		sync.run(ctx, { silent = false })
		return 0
	end)
	if syncCode ~= 0 then
		return syncCode
	end

	const checkCode = step("check", function()
		return check.run(ctx)
	end)
	if checkCode ~= 0 then
		return checkCode
	end

	if ctx.config.test ~= nil then
		const testCode = step("test", function()
			return test.run(ctx, {})
		end)
		if testCode ~= 0 then
			return testCode
		end
	end

	const buildCode = step("build", function()
		const ok, result = pcall(function()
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
