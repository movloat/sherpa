--!strict
-- VS Code setup: extension detection and a safe patch of `.vscode/settings.json`.

local fs = require("@std/fs")
local path = require("@std/path")
local process = require("@lute/process")

local context = require("@core/context")
local fsExtra = require("@utils/fs_extra")
local jsonc = require("@utils/jsonc")
local runner = require("@tools/runner")
local types = require("@src/types")

local Vscode = {}

local NESTING_PATTERN = "pesde.toml, pesde.lock, .luaurc, stylua.toml, default.project.json"
local extensionCache: { [string]: boolean }? = nil

--- Whether the project looks like it is open in VS Code.
function Vscode.detect(ctx: types.ProjectContext): boolean
	if fsExtra.isDir(context.vscodeDir(ctx)) then
		return true
	end
	if runner.which("code") ~= nil then
		return true
	end
	if process.env.TERM_PROGRAM == "vscode" then
		return true
	end
	return process.env.VSCODE_PID ~= nil
end

local function normalize(value: string): string
	return string.lower(string.match(value, "^%s*(.-)%s*$") or value)
end

local function listExtensions(): { [string]: boolean }
	if extensionCache then
		return extensionCache
	end

	local found: { [string]: boolean } = {}
	local code = runner.which("code")

	if code then
		local result = runner.run({ code, "--list-extensions" })
		if result.ok then
			for line in string.gmatch(result.stdout, "[^\r\n]+") do
				found[normalize(line)] = true
			end
		end
	end

	if next(found) == nil then
		-- Fallback: scan the extensions directory manually.
		local extensionsDir = path.format(path.join(process.homedir(), ".vscode", "extensions"))
		for _, name in fsExtra.listNames(extensionsDir) do
			found[normalize(name)] = true
		end
	end

	extensionCache = found
	return found
end

--- Whether an extension is installed, matched by prefix (`johnnymorganz.luau-lsp`).
function Vscode.hasExtension(prefix: string): boolean
	local target = normalize(prefix)
	for name in listExtensions() do
		if string.sub(name, 1, #target) == target then
			return true
		end
	end
	return false
end

--- Reset the extension list cache (for tests and `doctor`).
function Vscode.resetCache()
	extensionCache = nil
end

local function existingPatterns(existingText: string): { [string]: any }
	local parsed = jsonc.parse(existingText)
	if typeof(parsed) ~= "table" then
		return {}
	end

	local root = parsed :: { [string]: any }
	local patterns = root["explorer.fileNesting.patterns"]
	if typeof(patterns) ~= "table" then
		return {}
	end

	local copy: { [string]: any } = {}
	for key, value in patterns :: { [string]: any } do
		copy[key] = value
	end
	return copy
end

--- Patch `.vscode/settings.json`. Returns `true` if the file changed.
function Vscode.sync(ctx: types.ProjectContext): boolean
	local settingsPath = path.format(path.join(context.vscodeDir(ctx), "settings.json"))
	local existing = fsExtra.readFile(settingsPath) or ""
	local updates: { [string]: any } = {}
	local luauLsp = Vscode.hasExtension("johnnymorganz.luau-lsp")
	local styluaExt = Vscode.hasExtension("johnnymorganz.stylua")

	if luauLsp then
		updates["luau-lsp.require.mode"] = "relativeToFile"

		if ctx.config.project.runtime == "roblox" then
			updates["luau-lsp.sourcemap.enabled"] = true
			updates["luau-lsp.sourcemap.rojoProjectFile"] = "default.project.json"
			updates["luau-lsp.platform.type"] = "roblox"

			if fsExtra.isFile(ctx.globalTypesPath) then
				updates["luau-lsp.types.definitionFiles"] = { ".sherpa/globalTypes.d.luau" }
			end
		else
			updates["luau-lsp.sourcemap.enabled"] = false
			updates["luau-lsp.platform.type"] = "standard"
		end
	end

	if styluaExt then
		updates["[luau]"] = { ["editor.defaultFormatter"] = "JohnnyMorganz.stylua" }
	end

	if ctx.config.editor.nesting then
		local patterns = existingPatterns(existing)
		patterns["sherpa.toml"] = NESTING_PATTERN
		updates["explorer.fileNesting.enabled"] = true
		updates["explorer.fileNesting.patterns"] = patterns
	end

	if next(updates) == nil then
		return false
	end

	local patched = jsonc.patchTopLevel(existing, updates)
	return fsExtra.writeIfChanged(settingsPath, patched)
end

--- Check that `settings.json` is syntactically valid.
function Vscode.validate(ctx: types.ProjectContext): (boolean, string?)
	local settingsPath = path.format(path.join(context.vscodeDir(ctx), "settings.json"))
	local existing = fsExtra.readFile(settingsPath)
	if existing == nil then
		return true, nil
	end

	local ok, err = pcall(jsonc.parse, existing :: string)
	if not ok then
		return false, tostring(err)
	end

	return true, nil
end

--- Whether the project has a `.vscode/` directory.
function Vscode.isConfigured(ctx: types.ProjectContext): boolean
	return fs.exists(path.join(context.vscodeDir(ctx), "settings.json"))
end

return table.freeze(Vscode)
