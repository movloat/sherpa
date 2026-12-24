-- VS Code setup: extension detection and a safe patch of `.vscode/settings.json`.

const fs = require("@std/fs")
const path = require("@std/path")
const process = require("@lute/process")

const context = require("@core/context")
const fsExtra = require("@utils/fs_extra")
const jsonc = require("@utils/jsonc")
const jsonx = require("@utils/jsonx")
const runner = require("@tools/runner")
const types = require("@src/types")

const Vscode = {}

const NESTING_PATTERN =
	"pesde.toml, pesde.lock, rokit.toml, .luaurc, .gitignore, stylua.toml, default.project.json, sourcemap.json"
const HIDDEN_DIRECTORIES = { ".sherpa", ".vscode" }
const SCHEMA_ASSOCIATION = ".*sherpa\\.toml"
const SCHEMA_PATH = ".sherpa/sherpa.schema.json"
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

const function normalize(value: string): string
	return string.lower(string.match(value, "^%s*(.-)%s*$") or value)
end

const function listExtensions(): { [string]: boolean }
	if extensionCache then
		return extensionCache
	end

	const found: { [string]: boolean } = {}
	const code = runner.which("code")

	if code then
		const result = runner.run({ code, "--list-extensions" })
		if result.ok then
			for line in string.gmatch(result.stdout, "[^\r\n]+") do
				found[normalize(line)] = true
			end
		end
	end

	if next(found) == nil then
		-- Fallback: scan the extensions directory manually.
		const extensionsDir = path.format(path.join(process.homedir(), ".vscode", "extensions"))
		for _, name in fsExtra.listNames(extensionsDir) do
			found[normalize(name)] = true
		end
	end

	extensionCache = found
	return found
end

--- Whether an extension is installed, matched by prefix (`johnnymorganz.luau-lsp`).
function Vscode.hasExtension(prefix: string): boolean
	const target = normalize(prefix)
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

const function existingPatterns(existingText: string): { [string]: any }
	const parsed = jsonc.parse(existingText)
	if typeof(parsed) ~= "table" then
		return {}
	end

	const root = parsed :: { [string]: any }
	const patterns = root["explorer.fileNesting.patterns"]
	if typeof(patterns) ~= "table" then
		return {}
	end

	const copy: { [string]: any } = {}
	for key, value in patterns :: { [string]: any } do
		copy[key] = value
	end
	return copy
end

const function existingExcludes(existingText: string): { [string]: any }
	const parsed = jsonc.parse(existingText)
	if typeof(parsed) ~= "table" then
		return {}
	end

	const root = parsed :: { [string]: any }
	const excludes = root["files.exclude"]
	if typeof(excludes) ~= "table" then
		return {}
	end

	const copy: { [string]: any } = {}
	for key, value in excludes :: { [string]: any } do
		copy[key] = value
	end
	return copy
end

const function existingAssociations(existingText: string): { [string]: any }
	const parsed = jsonc.parse(existingText)
	if typeof(parsed) ~= "table" then
		return {}
	end

	const root = parsed :: { [string]: any }
	const associations = root["evenBetterToml.schema.associations"]
	if typeof(associations) ~= "table" then
		return {}
	end

	const copy: { [string]: any } = {}
	for key, value in associations :: { [string]: any } do
		copy[key] = value
	end
	return copy
end

--- Merge the TOML schema association over existing user associations.
function Vscode.schemaAssociations(existingText: string): { [string]: any }
	const associations = existingAssociations(existingText)
	associations[SCHEMA_ASSOCIATION] = SCHEMA_PATH
	return associations
end

--- Extensions every project wants, plus the Roblox-only ones.
function Vscode.recommendedExtensions(runtime: types.Runtime): { string }
	const list: { string } = { "johnnymorganz.luau-lsp", "johnnymorganz.stylua", "tamasfe.even-better-toml" }
	if runtime == "roblox" then
		table.insert(list, "evaera.vscode-rojo")
	end
	return list
end

--- Task definitions for `.vscode/tasks.json`, so the sherpa commands are one click away.
function Vscode.taskDefinitions(config: types.SherpaConfig): { any }
	const tasks: { any } = {
		{
			label = "sherpa: dev",
			type = "shell",
			command = "sherpa dev",
			problemMatcher = {},
			isBackground = true,
			group = "build",
		},
		{
			label = "sherpa: build",
			type = "shell",
			command = "sherpa build",
			problemMatcher = {},
			group = { kind = "build", isDefault = true },
		},
		{
			label = "sherpa: check",
			type = "shell",
			command = "sherpa check",
			problemMatcher = {},
			group = "test",
		},
	}

	if config.test then
		table.insert(tasks, {
			label = "sherpa: test",
			type = "shell",
			command = "sherpa test",
			problemMatcher = {},
			group = { kind = "test", isDefault = true },
		})
	end

	return tasks
end

const function readJsonTable(pathValue: string): { [string]: any }
	const text = fsExtra.readFile(pathValue)
	if text == nil then
		return {}
	end

	const ok, decoded = pcall(jsonc.parse, text :: string)
	if not ok or typeof(decoded) ~= "table" then
		return {}
	end

	return decoded :: { [string]: any }
end

const function listOf(value: any): { any }
	return if typeof(value) == "table" then value :: { any } else {}
end

--- Merge the recommended extensions into `.vscode/extensions.json`. Returns `true` if changed.
function Vscode.syncExtensions(ctx: types.ProjectContext): boolean
	const target = path.format(path.join(context.vscodeDir(ctx), "extensions.json"))
	const existing = readJsonTable(target)
	const recommendations = listOf(existing.recommendations)

	const seen: { [string]: boolean } = {}
	for _, entry in recommendations do
		if type(entry) == "string" then
			seen[string.lower(entry :: string)] = true
		end
	end

	local added = false
	for _, extension in Vscode.recommendedExtensions(ctx.config.project.runtime) do
		if not seen[extension] then
			table.insert(recommendations, extension)
			seen[extension] = true
			added = true
		end
	end

	if not added then
		return false
	end

	existing.recommendations = recommendations :: any
	return fsExtra.writeIfChanged(target, jsonx.encodePretty(existing) .. "\n")
end

--- Merge the sherpa tasks into `.vscode/tasks.json`. Returns `true` if changed.
function Vscode.syncTasks(ctx: types.ProjectContext): boolean
	const target = path.format(path.join(context.vscodeDir(ctx), "tasks.json"))
	const existing = readJsonTable(target)
	const tasks = listOf(existing.tasks)

	const labels: { [string]: boolean } = {}
	for _, task in tasks do
		if typeof(task) == "table" then
			const label = (task :: { [string]: any }).label
			if type(label) == "string" then
				labels[label :: string] = true
			end
		end
	end

	local added = false
	for _, task in Vscode.taskDefinitions(ctx.config) do
		const label = task.label :: string
		if not labels[label] then
			table.insert(tasks, task)
			labels[label] = true
			added = true
		end
	end

	if not added then
		return false
	end

	if existing.version == nil then
		existing.version = "2.0.0"
	end
	existing.tasks = tasks :: any
	return fsExtra.writeIfChanged(target, jsonx.encodePretty(existing) .. "\n")
end

--- Patch `.vscode/settings.json`. Returns `true` if the file changed.
function Vscode.syncSettings(ctx: types.ProjectContext): boolean
	const settingsPath = path.format(path.join(context.vscodeDir(ctx), "settings.json"))
	const existing = fsExtra.readFile(settingsPath) or ""
	const updates: { [string]: any } = {}
	const luauLsp = Vscode.hasExtension("johnnymorganz.luau-lsp")
	const styluaExt = Vscode.hasExtension("johnnymorganz.stylua")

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
		const patterns = existingPatterns(existing)
		patterns["sherpa.toml"] = NESTING_PATTERN
		const excludes = existingExcludes(existing)
		for _, directory in HIDDEN_DIRECTORIES do
			excludes[directory] = true
		end
		updates["explorer.fileNesting.enabled"] = true
		updates["explorer.fileNesting.patterns"] = patterns
		updates["files.exclude"] = excludes
	end

	updates["evenBetterToml.schema.associations"] = Vscode.schemaAssociations(existing)

	if next(updates) == nil then
		return false
	end

	const patched = jsonc.patchTopLevel(existing, updates)
	return fsExtra.writeIfChanged(settingsPath, patched)
end

--- Check that `settings.json` is syntactically valid.
function Vscode.validate(ctx: types.ProjectContext): (boolean, string?)
	const settingsPath = path.format(path.join(context.vscodeDir(ctx), "settings.json"))
	const existing = fsExtra.readFile(settingsPath)
	if existing == nil then
		return true, nil
	end

	const ok, err = pcall(jsonc.parse, existing :: string)
	if not ok then
		return false, tostring(err)
	end

	return true, nil
end

--- Whether the project has a `.vscode/` directory.
function Vscode.isConfigured(ctx: types.ProjectContext): boolean
	return fs.exists(path.join(context.vscodeDir(ctx), "settings.json"))
end

--- Write every VS Code file for the project. Returns the relative paths that changed.
function Vscode.sync(ctx: types.ProjectContext): { string }
	const changed: { string } = {}

	if Vscode.syncSettings(ctx) then
		table.insert(changed, ".vscode/settings.json")
	end

	if ctx.config.editor.extensions and Vscode.syncExtensions(ctx) then
		table.insert(changed, ".vscode/extensions.json")
	end

	if ctx.config.editor.tasks and Vscode.syncTasks(ctx) then
		table.insert(changed, ".vscode/tasks.json")
	end

	return changed
end

return table.freeze(Vscode)
