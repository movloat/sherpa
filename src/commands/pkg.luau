--!strict
-- `sherpa add|install|upgrade`: проброс в pesde + post-hook sync/sourcemap.

local errors = require("@utils/errors")
local pesde = require("@tools/pesde")
local rojo = require("@tools/rojo")
local state = require("@core/state")
local sync = require("@commands/sync")
local types = require("@src/types")
local ui = require("@utils/ui")

local Pkg = {}

--- Выполнить команду pesde и обновить производные конфиги.
function Pkg.run(ctx: types.ProjectContext, subcommand: string, args: { string }): number
	if not pesde.available() then
		errors.tool("pesde", "не найден в PATH")
	end

	local argv: { string } = { subcommand }
	for _, item in args do
		table.insert(argv, item)
	end

	local code = pesde.runInherit(argv, ctx.root)
	if code ~= 0 then
		return code
	end

	state.ensureSynced(ctx, function(project)
		sync.run(project, { silent = true })
	end)

	if ctx.config.project.runtime == "roblox" then
		local ok = pcall(rojo.sourcemap, ctx)
		if not ok then
			ui.warn("не удалось обновить sourcemap.json")
		end
	end

	ui.ok(`pesde {subcommand} завершён`)
	return 0
end

return table.freeze(Pkg)
