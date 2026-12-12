--!strict
-- `sherpa doctor`: environment and config diagnostics. Changes nothing on disk.

local path = require("@std/path")
local process = require("@lute/process")

local context = require("@core/context")
local editors = require("@editors/editors")
local fsExtra = require("@utils/fs_extra")
local runner = require("@tools/runner")
local rojoGenerator = require("@generators/rojo")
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
			`does not respond to --version: {failure or "?"} (is rokit.toml required in the project?)`
		)
		return
	end

	addRow(rows, name, "pass", version)
end

--- Local Studio plugin directories (`.rbxm`/`.rbxmx` installed manually).
local function localPluginDirs(): { string }
	local home = process.homedir()
	local dirs: { string } = {}

	if runner.isWindows() then
		local localAppData = process.env.LOCALAPPDATA
		if localAppData ~= nil then
			table.insert(dirs, path.format(path.join(localAppData, "Roblox", "Plugins")))
		end
	else
		table.insert(dirs, path.format(path.join(home, "Documents", "Roblox", "Plugins")))
	end

	return dirs
end

local function findLocalRojoPlugin(dirs: { string }): string?
	for _, directory in dirs do
		if fsExtra.isDir(directory) then
			for _, name in fsExtra.listNames(directory) do
				local lowered = string.lower(name)
				local extension = string.lower(path.extname(name))
				if string.find(lowered, "rojo", 1, true) ~= nil and (extension == ".rbxm" or extension == ".rbxmx") then
					return path.format(path.join(directory, name))
				end
			end
		end
	end

	return nil
end

--- Rojo asset in the Creator Store: plugins from there live in
--- `%LOCALAPPDATA%\Roblox\<userId>\InstalledPlugins\<assetId>\<version>\Plugin.rbxm`.
local ROJO_ASSET_ID = "13916111004"

local function findCloudRojoPlugin(): string?
	if not runner.isWindows() then
		return nil
	end

	local localAppData = process.env.LOCALAPPDATA
	if localAppData == nil then
		return nil
	end

	local robloxDir = path.format(path.join(localAppData, "Roblox"))
	for _, userDir in fsExtra.listNames(robloxDir) do
		local installed = path.format(path.join(robloxDir, userDir, "InstalledPlugins", ROJO_ASSET_ID))
		if fsExtra.isDir(installed) then
			for _, versionDir in fsExtra.listNames(installed) do
				local candidate = path.format(path.join(installed, versionDir, "Plugin.rbxm"))
				if fsExtra.isFile(candidate) then
					return candidate
				end
			end
		end
	end

	return nil
end

local function checkRojoPlugin(rows: { ReportRow })
	local found = findLocalRojoPlugin(localPluginDirs())
	if found == nil then
		found = findCloudRojoPlugin()
	end

	if found then
		addRow(rows, "Rojo plugin", "pass", found)
		return
	end

	addRow(
		rows,
		"Rojo plugin",
		"warn",
		"not found; install Rojo in Studio (Creator Store -> Plugins) or as a local .rbxm"
	)
end

--- Run the checks. Returns the exit code (1 if any `fail`).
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
		addRow(rows, "rojo", "skip", `not needed for {ctx.config.project.runtime}`)
	end

	local testConfig = ctx.config.test
	if testConfig then
		checkBinary(rows, if testConfig.runner == "rocale" then "rocale-cli" else testConfig.runner, true)
	else
		addRow(rows, "test runner", "skip", "[test] section is not configured")
	end

	if fsExtra.isFile(context.pathOf(ctx, ".luaurc")) then
		addRow(rows, ".luaurc", "pass", nil)
	else
		addRow(rows, ".luaurc", "fail", "run 'sherpa sync'")
	end

	if isRoblox then
		if fsExtra.isFile(ctx.globalTypesPath) then
			addRow(rows, ".sherpa/globalTypes.d.luau", "pass", nil)
		else
			addRow(rows, ".sherpa/globalTypes.d.luau", "warn", "no Roblox types")
		end

		if fsExtra.isDir(context.pathOf(ctx, "roblox_packages")) then
			local projectText = fsExtra.readFile(context.pathOf(ctx, "default.project.json"))
			if projectText == nil then
				addRow(rows, "roblox packages", "warn", "default.project.json is missing")
			elseif rojoGenerator.mapsPath(projectText :: string, "roblox_packages") then
				addRow(rows, "roblox packages", "pass", "linked in default.project.json")
			else
				addRow(rows, "roblox packages", "warn", "not linked; run 'sherpa sync --force-rojo'")
			end
		end
	end

	if sync.isInitialized(ctx) then
		if state.needsSync(ctx) then
			addRow(rows, "state", "warn", "config changed; run 'sherpa sync'")
		else
			addRow(rows, "state", "pass", "hash is up to date")
		end
	else
		addRow(rows, "state", "warn", ".sherpa/state.json is missing")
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
		ui.error(`problems: {failed}`)
		return 1
	end

	ui.ok("environment looks good")
	return 0
end

return table.freeze(Doctor)
