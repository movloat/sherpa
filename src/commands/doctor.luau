--!strict
-- `sherpa doctor`: диагностика окружения и конфигов. Ничего не меняет на диске.

local path = require("@std/path")
local process = require("@lute/process")

local context = require("@core/context")
local editors = require("@editors/editors")
local fsExtra = require("@utils/fs_extra")
local runner = require("@tools/runner")
local state = require("@core/state")
local sync = require("@commands/sync")
local types = require("@src/types")
local ui = require("@utils/ui")

local Doctor = {}

export type ReportRow = {
	label: string,
	status: "pass" | "fail" | "skip" | "warn",
	detail: string?,
}

local BASE_BINARIES: { string } = { "git", "pesde", "stylua", "luau-lsp", "darklua" }

local function addRow(rows: { ReportRow }, label: string, status: "pass" | "fail" | "skip" | "warn", detail: string?)
	local row: ReportRow = { label = label, status = status, detail = detail }
	table.insert(rows, row)
end

local function checkBinary(rows: { ReportRow }, name: string, required: boolean)
	local binary, version, failure = runner.probe(name)

	if binary == nil then
		addRow(rows, name, if required then "fail" else "warn", failure)
		return
	end

	if version == nil then
		addRow(
			rows,
			name,
			"warn",
			`не отвечает на --version: {failure or "?"} (нужен rokit.toml в проекте?)`
		)
		return
	end

	addRow(rows, name, "pass", version)
end

local function studioPluginsDir(): string
	local home = process.homedir()

	if runner.isWindows() then
		local localAppData = process.env.LOCALAPPDATA
		if localAppData ~= nil then
			return path.format(path.join(localAppData, "Roblox", "Plugins"))
		end
		return path.format(path.join(home, "AppData", "Local", "Roblox", "Plugins"))
	end

	return path.format(path.join(home, "Documents", "Roblox", "Plugins"))
end

local function checkRojoPlugin(rows: { ReportRow })
	local pluginsDir = studioPluginsDir()
	if not fsExtra.isDir(pluginsDir) then
		addRow(rows, "Rojo plugin", "warn", `каталог плагинов Studio не найден ({pluginsDir})`)
		return
	end

	for _, name in fsExtra.listNames(pluginsDir) do
		local lowered = string.lower(name)
		local extension = string.lower(path.extname(name))
		if string.find(lowered, "rojo", 1, true) ~= nil and (extension == ".rbxm" or extension == ".rbxmx") then
			addRow(rows, "Rojo plugin", "pass", name)
			return
		end
	end

	addRow(
		rows,
		"Rojo plugin",
		"warn",
		"плагин не найден; установите Rojo из Studio → Plugins"
	)
end

--- Прогнать проверки. Возвращает код возврата (1 при наличии `fail`).
function Doctor.run(ctx: types.ProjectContext): number
	local rows: { ReportRow } = {}
	local isRoblox = ctx.config.project.runtime == "roblox"

	addRow(rows, "sherpa.toml", "pass", ctx.configPath)

	for _, name in BASE_BINARIES do
		checkBinary(rows, name, true)
	end

	if isRoblox then
		checkBinary(rows, "rojo", true)
		checkRojoPlugin(rows)
	else
		addRow(rows, "rojo", "skip", `не нужен для {ctx.config.project.runtime}`)
	end

	local testConfig = ctx.config.test
	if testConfig then
		checkBinary(rows, if testConfig.runner == "rocale" then "rocale-cli" else testConfig.runner, true)
	else
		addRow(rows, "test runner", "skip", "секция [test] не настроена")
	end

	if fsExtra.isFile(context.pathOf(ctx, ".luaurc")) then
		addRow(rows, ".luaurc", "pass", nil)
	else
		addRow(rows, ".luaurc", "fail", "запустите 'sherpa sync'")
	end

	if isRoblox then
		if fsExtra.isFile(ctx.globalTypesPath) then
			addRow(rows, ".sherpa/globalTypes.d.luau", "pass", nil)
		else
			addRow(rows, ".sherpa/globalTypes.d.luau", "warn", "нет типов Roblox")
		end
	end

	if sync.isInitialized(ctx) then
		if state.needsSync(ctx) then
			addRow(rows, "state", "warn", "конфиг изменился, нужен 'sherpa sync'")
		else
			addRow(rows, "state", "pass", "хэш актуален")
		end
	else
		addRow(rows, "state", "warn", ".sherpa/state.json отсутствует")
	end

	local editorOk, editorError = editors.validate(ctx)
	addRow(rows, "editor settings", if editorOk then "pass" else "fail", editorError)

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
		ui.error(`проблем: {failed}`)
		return 1
	end

	ui.ok("окружение в порядке")
	return 0
end

return table.freeze(Doctor)
