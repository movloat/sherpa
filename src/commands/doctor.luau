--!strict
-- `sherpa doctor [--fix]`: environment and config diagnostics.
--
-- Without `--fix` nothing on disk changes. With it, the repairable rows are fixed first
-- (`sync`, `rokit install`) and the report runs afterwards, so the output shows the result.

local path = require("@std/path")
local process = require("@lute/process")

local context = require("@core/context")
local editors = require("@editors/editors")
local fsExtra = require("@utils/fs_extra")
local jsonc = require("@utils/jsonc")
local runner = require("@tools/runner")
local rojoGenerator = require("@generators/rojo")
local state = require("@core/state")
local sync = require("@commands/sync")
local toolchain = require("@src/toolchain")
local types = require("@src/types")
local ui = require("@utils/ui")

local Doctor = {}

export type Options = {
	fix: boolean?,
}

export type ReportRow = {
	label: string,
	status: "pass" | "fail" | "skip" | "warn",
	detail: string?,
}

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
			`does not respond to --version: {failure or "?"} (run 'rokit install' in the project?)`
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
		"not found; install Rojo in Studio (Creator Store -> Plugins) or run 'rojo plugin install'"
	)
end

--- Aliases the runtime typedef setup is expected to add to `.luaurc`.
local RUNTIME_ALIAS: { [string]: string } = {
	lune = "lune",
	lute = "std",
}

local function checkRuntimeTypes(rows: { ReportRow }, ctx: types.ProjectContext)
	local expected = RUNTIME_ALIAS[ctx.config.project.runtime]
	if expected == nil then
		return
	end

	local text = fsExtra.readFile(context.pathOf(ctx, ".luaurc"))
	if text == nil then
		addRow(rows, `{ctx.config.project.runtime} types`, "fail", ".luaurc is missing; run 'sherpa sync'")
		return
	end

	local ok, decoded = pcall(jsonc.parse, text :: string)
	if not ok or typeof(decoded) ~= "table" then
		addRow(rows, `{ctx.config.project.runtime} types`, "fail", ".luaurc is not valid JSON")
		return
	end

	local aliases = (decoded :: { [string]: any }).aliases
	if typeof(aliases) ~= "table" or (aliases :: { [string]: any })[expected] == nil then
		addRow(
			rows,
			`{ctx.config.project.runtime} types`,
			"warn",
			`no @{expected} alias; install {ctx.config.project.runtime} and run 'sherpa doctor --fix'`
		)
		return
	end

	addRow(rows, `{ctx.config.project.runtime} types`, "pass", `@{expected} is mapped in .luaurc`)
end

local function checkRokit(rows: { ReportRow }, ctx: types.ProjectContext)
	local binary = runner.which("rokit")
	if binary == nil then
		addRow(rows, "rokit", "warn", "not found in PATH; 'sherpa doctor --fix' cannot install the toolchain")
		return
	end

	if not fsExtra.isFile(context.pathOf(ctx, "rokit.toml")) then
		addRow(rows, "rokit", "warn", "rokit.toml is missing; run 'sherpa sync'")
		return
	end

	addRow(rows, "rokit", "pass", "rokit.toml present")
end

--- Repairs that `--fix` can perform. Returns a short description of everything it changed.
function Doctor.fix(ctx: types.ProjectContext): { string }
	local actions: { string } = {}

	if runner.which("rokit") ~= nil and fsExtra.isFile(context.pathOf(ctx, "rokit.toml")) then
		local code = runner.runInherit({ "rokit", "install", "--no-trust-check" }, { cwd = ctx.root })
		table.insert(actions, if code == 0 then "rokit install" else `rokit install failed (code {code})`)
	end

	local summary = sync.run(ctx, { silent = true })
	if #summary.changed > 0 then
		table.insert(actions, `sync: {table.concat(summary.changed, ", ")}`)
	end

	return actions
end

--- Run the checks. Returns the exit code (1 if any `fail`).
function Doctor.run(ctx: types.ProjectContext, options: Options?): number
	local opts: Options = options or {}

	if opts.fix then
		ui.header("Repairing")
		for _, action in Doctor.fix(ctx) do
			ui.ok(action)
		end
	end

	local rows: { ReportRow } = {}
	local isRoblox = ctx.config.project.runtime == "roblox"
	local tools = toolchain.doctorTools(ctx.config)
	local reported: { [string]: boolean } = {}

	addRow(rows, "sherpa.toml", "pass", ctx.configPath)

	checkBinary(rows, "git", false)
	for _, name in tools do
		reported[name] = true
		checkBinary(rows, name, true)
	end
	checkRokit(rows, ctx)

	if isRoblox then
		checkRojoPlugin(rows)
	else
		addRow(rows, "rojo", "skip", `not needed for {ctx.config.project.runtime}`)
	end

	local testConfig = ctx.config.test
	if testConfig then
		local binary = toolchain.runnerBinary(testConfig.runner)
		-- The runtime a test runner needs is often already pinned and reported above.
		if not reported[binary] then
			checkBinary(rows, binary, true)
		end
	else
		addRow(rows, "test runner", "skip", "[test] section is not configured")
	end

	if fsExtra.isFile(context.pathOf(ctx, ".luaurc")) then
		addRow(rows, ".luaurc", "pass", nil)
	else
		addRow(rows, ".luaurc", "fail", "run 'sherpa sync'")
	end

	checkRuntimeTypes(rows, ctx)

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
				addRow(rows, "roblox packages", "warn", "not linked; run 'sherpa sync'")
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
