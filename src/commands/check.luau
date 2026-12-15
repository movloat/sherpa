-- `sherpa check`: stylua --check + luau-lsp analyze, plus `lute check`/`lute lint` on Lute.

const luauLsp = require("@tools/luau_lsp")
const lute = require("@tools/lute")
const rojo = require("@tools/rojo")
const runner = require("@tools/runner")
const fsExtra = require("@utils/fs_extra")
const state = require("@core/state")
const stylua = require("@tools/stylua")
const sync = require("@commands/sync")
const tasks = require("@core/tasks")
const types = require("@src/types")
const ui = require("@utils/ui")

const Check = {}

export type Row = {
	label: string,
	status: "pass" | "fail" | "skip" | "warn",
	detail: string?,
}

const function detailOf(result: types.RunResult): string?
	if result.ok then
		return nil
	end

	const source = if result.stderr ~= "" then result.stderr else result.stdout
	const trimmed = string.match(source, "^%s*(.-)%s*$") or ""
	if trimmed == "" then
		return `exit code {result.exitcode}`
	end

	return runner.tail(trimmed, 6)
end

--- Run one extra command and record it as a row.
const function addRow(rows: { Row }, label: string, argv: { string }, root: string)
	const result = runner.run(argv, { cwd = root })
	const row: Row = {
		label = label,
		status = if result.ok then "pass" else "fail",
		detail = detailOf(result),
	}
	table.insert(rows, row)
end

--- Run quality checks. Returns the exit code (1 if something failed).
function Check.run(ctx: types.ProjectContext): number
	state.ensureSynced(ctx, function(project)
		sync.run(project, { silent = true })
	end)

	const hookCode = tasks.runHook(ctx, "pre_check")
	if hookCode ~= 0 then
		return hookCode
	end

	const rows: { Row } = {}
	const src = ctx.config.project.src

	if ctx.config.project.runtime == "roblox" and not fsExtra.isFile(ctx.sourcemapPath) then
		const ok, err = pcall(rojo.sourcemap, ctx)
		if not ok then
			ui.warn(`could not build sourcemap.json: {tostring(err)}`)
		end
	end

	if ctx.config.check.format then
		const result = stylua.check(ctx, { src })
		const row: Row = {
			label = "stylua --check",
			status = if result.ok then "pass" else "fail",
			detail = detailOf(result),
		}
		table.insert(rows, row)
	end

	const analyzed = luauLsp.analyze(ctx, { src })
	const analyzeRow: Row = {
		label = "luau-lsp analyze",
		status = if analyzed.ok then "pass" else "fail",
		detail = detailOf(analyzed),
	}
	table.insert(rows, analyzeRow)

	if ctx.config.project.runtime == "lute" and ctx.config.check.lute then
		if lute.available() then
			addRow(rows, "lute check", lute.checkCommand({ src }), ctx.root)
			addRow(rows, "lute lint", lute.lintCommand({ src }), ctx.root)
		else
			const skipRow: Row = { label = "lute check", status = "skip", detail = "lute not found in PATH" }
			table.insert(rows, skipRow)
		end
	end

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
		ui.error(`checks failed: {failed}`)
		return 1
	end

	ui.ok("checks passed")
	return 0
end

return table.freeze(Check)
