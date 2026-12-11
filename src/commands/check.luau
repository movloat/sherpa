--!strict
-- `sherpa check`: stylua --check + luau-lsp analyze.

local luauLsp = require("@tools/luau_lsp")
local rojo = require("@tools/rojo")
local runner = require("@tools/runner")
local fsExtra = require("@utils/fs_extra")
local state = require("@core/state")
local stylua = require("@tools/stylua")
local sync = require("@commands/sync")
local types = require("@src/types")
local ui = require("@utils/ui")

local Check = {}

export type Row = {
	label: string,
	status: "pass" | "fail" | "skip" | "warn",
	detail: string?,
}

local function detailOf(result: types.RunResult): string?
	if result.ok then
		return nil
	end

	local source = if result.stderr ~= "" then result.stderr else result.stdout
	local trimmed = string.match(source, "^%s*(.-)%s*$") or ""
	if trimmed == "" then
		return `код {result.exitcode}`
	end

	return runner.tail(trimmed, 6)
end

--- Прогнать проверки качества. Возвращает код возврата (1, если что-то упало).
function Check.run(ctx: types.ProjectContext): number
	state.ensureSynced(ctx, function(project)
		sync.run(project, { silent = true })
	end)

	local rows: { Row } = {}
	local src = ctx.config.project.src

	if ctx.config.project.runtime == "roblox" and not fsExtra.isFile(ctx.sourcemapPath) then
		local ok, err = pcall(rojo.sourcemap, ctx)
		if not ok then
			ui.warn(`не удалось собрать sourcemap.json: {tostring(err)}`)
		end
	end

	if ctx.config.check.format then
		local result = stylua.check(ctx, { src })
		local row: Row = {
			label = "stylua --check",
			status = if result.ok then "pass" else "fail",
			detail = detailOf(result),
		}
		table.insert(rows, row)
	end

	local analyzed = luauLsp.analyze(ctx, { src })
	local analyzeRow: Row = {
		label = "luau-lsp analyze",
		status = if analyzed.ok then "pass" else "fail",
		detail = detailOf(analyzed),
	}
	table.insert(rows, analyzeRow)

	local failed = 0
	for _, row in rows do
		if row.status == "fail" then
			failed += 1
		end
	end

	ui.newline()
	ui.report(rows)
	ui.newline()

	if failed > 0 then
		ui.error(`проверки не прошли: {failed}`)
		return 1
	end

	ui.ok("проверки прошли")
	return 0
end

return table.freeze(Check)
