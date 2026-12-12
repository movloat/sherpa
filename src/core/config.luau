--!strict
-- Parsing, validation, and normalization of `sherpa.toml`.

local toml = require("@batteries/toml")
local errors = require("@utils/errors")
local fsExtra = require("@utils/fs_extra")
local types = require("@src/types")

local Config = {}

export type Raw = { [string]: any }

local RUNTIME_TARGETS: { [string]: { string } } = {
	roblox = { "game", "plugin", "package" },
	lune = { "general", "package" },
	lute = { "general", "package" },
}

local DEFAULT_TARGET: { [string]: string } = {
	roblox = "game",
	lune = "general",
	lute = "general",
}

--- Entrypoint used by `run`/`dev`/`build` when `project.entry` is not set.
local DEFAULT_ENTRY: { [string]: string } = {
	roblox = "src/main.server.luau",
	lune = "src/main.luau",
	lute = "src/main.luau",
}

local EDITOR_TYPES: { string } = { "vscode", "zed", "neovim", "none" }
local TEST_RUNNERS: { string } = { "lune", "lute", "rocale" }

local function contains(list: { string }, value: string): boolean
	for _, item in list do
		if item == value then
			return true
		end
	end
	return false
end

local function expectTable(value: any, path: string): Raw
	if typeof(value) ~= "table" then
		errors.config(`section [{path}] must be a table`)
	end
	return value :: Raw
end

local function optionalTable(value: any, path: string): Raw?
	if value == nil then
		return nil
	end
	if typeof(value) ~= "table" then
		errors.config(`section [{path}] must be a table`)
	end
	return value :: Raw
end

local function expectString(value: any, path: string): string
	if type(value) ~= "string" then
		errors.config(`field {path} must be a string`)
	end
	return value :: string
end

local function optionalString(value: any, path: string): string?
	if value == nil then
		return nil
	end
	return expectString(value, path)
end

local function optionalNumber(value: any, path: string): number?
	if value == nil then
		return nil
	end
	if type(value) ~= "number" then
		errors.config(`field {path} must be a number`)
	end
	return value :: number
end

local function expectBoolean(value: any, path: string, default: boolean): boolean
	if value == nil then
		return default
	end
	if type(value) ~= "boolean" then
		errors.config(`field {path} must be true or false`)
	end
	return value :: boolean
end

local function parseAliases(raw: any): { [string]: string }
	local result: { [string]: string } = {}
	local section = optionalTable(raw, "aliases")
	if section == nil then
		return result
	end

	for key, value in section do
		if type(key) ~= "string" or type(value) ~= "string" then
			errors.config("aliases: keys and values must be strings")
		end

		local name = key :: string
		if string.sub(name, 1, 1) == "@" then
			name = string.sub(name, 2)
		end
		result[name] = value :: string
	end

	return result
end

local function parseDefine(raw: any, path: string): { [string]: types.TomlScalar }
	local result: { [string]: types.TomlScalar } = {}
	local section = optionalTable(raw, path)
	if section == nil then
		return result
	end

	for key, value in section do
		local kind = type(value)
		if kind ~= "string" and kind ~= "number" and kind ~= "boolean" then
			errors.config(`{path}.{key}: only string, number or boolean values are allowed`)
		end
		result[key] = value :: types.TomlScalar
	end

	return result
end

--- Copy a define table (the parser must never hand out the defaults' own table).
local function copyDefine(source: { [string]: types.TomlScalar }): { [string]: types.TomlScalar }
	local result: { [string]: types.TomlScalar } = {}
	for key, value in source do
		result[key] = value
	end
	return result
end

--- Merge `override` over `base` (a profile's `define` only replaces the keys it names).
local function mergeDefine(
	base: { [string]: types.TomlScalar },
	override: { [string]: types.TomlScalar }
): { [string]: types.TomlScalar }
	local result = copyDefine(base)
	for key, value in override do
		result[key] = value
	end
	return result
end

local function parseProject(raw: any): types.ProjectConfig
	local section = expectTable(raw, "project")
	local name = string.match(expectString(section.name, "project.name"), "^%s*(.-)%s*$") or ""
	if name == "" then
		errors.config("project.name must not be empty")
	end
	if string.find(name, "%c") ~= nil then
		errors.config("project.name must not contain newlines or other control characters")
	end

	local runtime = expectString(section.runtime, "project.runtime")
	if not contains({ "roblox", "lune", "lute" }, runtime) then
		errors.config(`project.runtime: invalid value "{runtime}" (expected roblox, lune or lute)`)
	end

	local allowed = RUNTIME_TARGETS[runtime]
	local target = optionalString(section.target, "project.target")
	if target == nil then
		target = DEFAULT_TARGET[runtime]
	end

	if target == nil or not contains(allowed, target) then
		errors.config(
			`project.target: runtime "{runtime}" allows only {table.concat(allowed, ", ")}, got "{tostring(target)}"`
		)
	end

	local src = optionalString(section.src, "project.src") or "src"

	local entry = optionalString(section.entry, "project.entry") or DEFAULT_ENTRY[runtime] or "src/main.luau"
	if string.sub(entry, 1, 1) == "/" or (entry):match("^%a:[/\\]") then
		errors.config(`project.entry must be relative to the project root, got "{entry}"`)
	end

	return {
		name = name,
		runtime = runtime :: types.Runtime,
		target = (target :: any) :: types.Target,
		src = src,
		entry = entry,
	}
end

local function parseEditor(raw: any): types.EditorConfig
	local section = optionalTable(raw, "editor")
	if section == nil then
		return { type = "none", nesting = true, extensions = true, tasks = true }
	end

	local editorType = optionalString(section.type, "editor.type") or "none"
	if not contains(EDITOR_TYPES, editorType) then
		errors.config(`editor.type: expected one of {table.concat(EDITOR_TYPES, ", ")}, got "{editorType}"`)
	end

	return {
		type = editorType :: types.EditorType,
		nesting = expectBoolean(section.nesting, "editor.nesting", true),
		extensions = expectBoolean(section.extensions, "editor.extensions", true),
		tasks = expectBoolean(section.tasks, "editor.tasks", true),
	}
end

--- Defaults of the two built-in profiles.
local DEV_DEFAULTS: types.BuildProfileConfig = {
	minify = false,
	inline_constants = false,
	sourcemap = true,
	define = {},
	output = nil,
}

local PROD_DEFAULTS: types.BuildProfileConfig = {
	minify = true,
	inline_constants = true,
	sourcemap = false,
	define = {},
	output = nil,
}

--- Overlay one `[build.*]` section on a base profile.
local function overlayProfile(raw: any, path: string, base: types.BuildProfileConfig): types.BuildProfileConfig
	local section = optionalTable(raw, path)
	local result: types.BuildProfileConfig = {
		minify = base.minify,
		inline_constants = base.inline_constants,
		sourcemap = base.sourcemap,
		define = copyDefine(base.define),
		output = base.output,
	}

	if section == nil then
		return result
	end

	result.minify = expectBoolean(section.minify, `{path}.minify`, base.minify)
	result.inline_constants = expectBoolean(section.inline_constants, `{path}.inline_constants`, base.inline_constants)
	result.sourcemap = expectBoolean(section.sourcemap, `{path}.sourcemap`, base.sourcemap)
	result.define = mergeDefine(base.define, parseDefine(section.define, `{path}.define`))

	local output = optionalString(section.output, `{path}.output`)
	if output ~= nil then
		result.output = output
	end

	return result
end

--- Reserved names: they already exist as `[build.dev]` and `[build.prod]`.
local RESERVED_PROFILES = { dev = true, prod = true }

local function parseBuild(raw: any): types.BuildConfig
	local section = optionalTable(raw, "build")
	local devRaw = if section then section.dev else nil
	local prodRaw = if section then section.prod else nil
	local profilesRaw = optionalTable(if section then section.profiles else nil, "build.profiles")

	local dev = overlayProfile(devRaw, "build.dev", DEV_DEFAULTS)
	local prod = overlayProfile(prodRaw, "build.prod", PROD_DEFAULTS)
	local profiles: types.BuildProfilesConfig = {}

	if profilesRaw == nil then
		return { dev = dev, prod = prod, profiles = profiles }
	end

	local definitions: { [string]: { [string]: any } } = {}

	for name, value in profilesRaw do
		if type(name) ~= "string" then
			errors.config("build.profiles: profile names must be strings")
		end

		local profileName = name :: string
		if string.match(profileName, "^[%w_%-]+$") == nil then
			errors.config(`build.profiles."{profileName}": use letters, digits, "_" or "-" only`)
		end
		if RESERVED_PROFILES[profileName] then
			errors.config(`build.profiles.{profileName}: "[build.{profileName}]" already exists`)
		end

		definitions[profileName] = expectTable(value, `build.profiles.{profileName}`)
	end

	local visited: { [string]: boolean } = {}

	local function availableNames(): string
		local names: { string } = { "dev", "prod" }
		for name in definitions do
			table.insert(names, name :: string)
		end
		table.sort(names)
		return table.concat(names, ", ")
	end

	local function resolve(name: string): types.BuildProfileConfig
		local cached = profiles[name]
		if cached then
			return cached
		end

		if visited[name] then
			errors.config(`build.profiles.{name}: inherits cycle`)
		end

		local definition = definitions[name]
		if definition == nil then
			errors.config(`build.profiles.{name}: unknown profile (available: {availableNames()})`)
		end

		visited[name] = true

		local parent = optionalString(definition.inherits, `build.profiles.{name}.inherits`) or "prod"
		local base: types.BuildProfileConfig
		if parent == "dev" then
			base = dev
		elseif parent == "prod" then
			base = prod
		elseif definitions[parent] == nil then
			errors.config(`build.profiles.{name}.inherits: unknown profile "{parent}" (available: {availableNames()})`)
		else
			base = resolve(parent)
		end

		local resolved = overlayProfile(definition, `build.profiles.{name}`, base)
		profiles[name] = resolved
		visited[name] = nil

		return resolved
	end

	for name in definitions do
		resolve(name)
	end

	return { dev = dev, prod = prod, profiles = profiles }
end

local function parseTest(raw: any): types.TestConfig?
	local section = optionalTable(raw, "test")
	if section == nil then
		return nil
	end

	local runner = expectString(section.runner, "test.runner")
	if not contains(TEST_RUNNERS, runner) then
		errors.config(`test.runner: expected one of {table.concat(TEST_RUNNERS, ", ")}, got "{runner}"`)
	end

	return {
		runner = runner :: types.TestRunner,
		entrypoint = expectString(section.entrypoint, "test.entrypoint"),
	}
end

local function parseCheck(raw: any): types.CheckConfig
	local section = optionalTable(raw, "check")
	if section == nil then
		return { strict = true, format = true, lute = true }
	end

	return {
		strict = expectBoolean(section.strict, "check.strict", true),
		format = expectBoolean(section.format, "check.format", true),
		lute = expectBoolean(section.lute, "check.lute", true),
	}
end

local function parseStringList(value: any, path: string): { string }
	local result: { string } = {}
	if value == nil then
		return result
	end

	if typeof(value) ~= "table" then
		errors.config(`{path} must be an array of strings`)
	end

	for _, item in value :: { any } do
		if type(item) ~= "string" then
			errors.config(`{path} must contain strings only`)
		end
		table.insert(result, item :: string)
	end

	return result
end

--- `[tasks]`: `name = "command"` or `name = { cmd = "...", watch = ["..."] }`.
local function parseTasks(raw: any): types.TasksConfig
	local section = optionalTable(raw, "tasks")
	local result: types.TasksConfig = {}
	if section == nil then
		return result
	end

	for name, value in section do
		if type(name) ~= "string" then
			errors.config("tasks: task names must be strings")
		end

		local taskName = name :: string
		if string.match(taskName, "^[%w_%-%.]+$") == nil then
			errors.config(`tasks."{taskName}": use letters, digits, "_", "-" or "." only`)
		end

		if type(value) == "string" then
			local cmd = string.match(value :: string, "^%s*(.-)%s*$") or ""
			if cmd == "" then
				errors.config(`tasks.{taskName}: the command must not be empty`)
			end
			result[taskName] = { cmd = cmd, watch = {} }
		elseif typeof(value) == "table" then
			local definition = value :: { [string]: any }
			local cmd = expectString(definition.cmd, `tasks.{taskName}.cmd`)
			if string.match(cmd, "^%s*$") ~= nil then
				errors.config(`tasks.{taskName}.cmd: the command must not be empty`)
			end
			result[taskName] = {
				cmd = cmd,
				watch = parseStringList(definition.watch, `tasks.{taskName}.watch`),
			}
		else
			errors.config(`tasks.{taskName}: expected a command string or a table with "cmd"`)
		end
	end

	return result
end

local HOOK_NAMES = { "pre_build", "post_build", "pre_check", "pre_test" }

--- `[hooks]`: task names to run around `build`, `check` and `test`.
local function parseHooks(raw: any, tasks: types.TasksConfig): types.HooksConfig
	local result: types.HooksConfig = { pre_build = {}, post_build = {}, pre_check = {}, pre_test = {} }
	local section = optionalTable(raw, "hooks")
	if section == nil then
		return result
	end

	for key, value in section do
		if type(key) ~= "string" or not contains(HOOK_NAMES, key :: string) then
			errors.config(`hooks: unknown hook "{tostring(key)}" (expected {table.concat(HOOK_NAMES, ", ")})`)
		end

		local names = parseStringList(value, `hooks.{key}`)
		for _, taskName in names do
			if tasks[taskName] == nil then
				local available: { string } = {}
				for name in tasks do
					table.insert(available, name)
				end
				table.sort(available)
				errors.config(
					`hooks.{key}: unknown task "{taskName}"`
						.. if #available > 0
							then ` (available: {table.concat(available, ", ")})`
							else " (no [tasks] defined)"
				)
			end
		end

		if key == "pre_build" then
			result.pre_build = names
		elseif key == "post_build" then
			result.post_build = names
		elseif key == "pre_check" then
			result.pre_check = names
		else
			result.pre_test = names
		end
	end

	return result
end

local function parseTools(raw: any): types.ToolOverrides
	local section = optionalTable(raw, "tools")
	if section == nil then
		return {}
	end

	local result: types.ToolOverrides = {}

	local stylua = optionalTable(section.stylua, "tools.stylua")
	if stylua then
		local options: types.StyluaOptions = {}

		local columnWidth = optionalNumber(stylua.column_width, "tools.stylua.column_width")
		if columnWidth then
			options.column_width = columnWidth
		end

		local lineEndings = optionalString(stylua.line_endings, "tools.stylua.line_endings")
		if lineEndings then
			options.line_endings = lineEndings
		end

		local indentType = optionalString(stylua.indent_type, "tools.stylua.indent_type")
		if indentType then
			options.indent_type = indentType
		end

		local indentWidth = optionalNumber(stylua.indent_width, "tools.stylua.indent_width")
		if indentWidth then
			options.indent_width = indentWidth
		end

		local quoteStyle = optionalString(stylua.quote_style, "tools.stylua.quote_style")
		if quoteStyle then
			options.quote_style = quoteStyle
		end

		local callParentheses = optionalString(stylua.call_parentheses, "tools.stylua.call_parentheses")
		if callParentheses then
			options.call_parentheses = callParentheses
		end

		local collapseSimple =
			optionalString(stylua.collapse_simple_statement, "tools.stylua.collapse_simple_statement")
		if collapseSimple then
			options.collapse_simple_statement = collapseSimple
		end

		result.stylua = options
	end

	local darklua = optionalTable(section.darklua, "tools.darklua")
	if darklua then
		local extra: { types.TomlValue } = {}
		if darklua.extra_rules ~= nil then
			if typeof(darklua.extra_rules) ~= "table" then
				errors.config("tools.darklua.extra_rules must be an array")
			end
			for _, rule in darklua.extra_rules do
				table.insert(extra, rule :: types.TomlValue)
			end
		end
		result.darklua = { extra_rules = extra }
	end

	local rojo = optionalTable(section.rojo, "tools.rojo")
	if rojo then
		result.rojo = { port = optionalNumber(rojo.port, "tools.rojo.port") }
	end

	return result
end

--- Parse the contents of `sherpa.toml`.
function Config.parse(text: string): types.SherpaConfig
	local ok, decoded = pcall(toml.deserialize, text)
	if not ok then
		errors.config(`failed to parse sherpa.toml: {tostring(decoded)}`)
	end
	if typeof(decoded) ~= "table" then
		errors.config("sherpa.toml is empty or contains no table")
	end

	local raw = decoded :: Raw
	local tasks = parseTasks(raw.tasks)

	return {
		project = parseProject(raw.project),
		aliases = parseAliases(raw.aliases),
		editor = parseEditor(raw.editor),
		build = parseBuild(raw.build),
		tasks = tasks,
		hooks = parseHooks(raw.hooks, tasks),
		test = parseTest(raw.test),
		check = parseCheck(raw.check),
		tools = parseTools(raw.tools),
	}
end

--- Read and parse `sherpa.toml` at the given path.
function Config.load(configPath: string): types.SherpaConfig
	local text = fsExtra.readFile(configPath)
	if text == nil then
		errors.config(`sherpa.toml not found at {configPath}`)
	end
	return Config.parse(text :: string)
end

--- Default port of the Rojo dev server.
function Config.rojoPort(config: types.SherpaConfig): number
	if config.tools.rojo and config.tools.rojo.port then
		return config.tools.rojo.port :: number
	end
	return 34872
end

--- Every build profile name: `dev`, `prod`, then the named ones, sorted.
function Config.profileNames(config: types.SherpaConfig): { string }
	local names: { string } = { "dev", "prod" }

	local custom: { string } = {}
	for name in config.build.profiles do
		table.insert(custom, name)
	end
	table.sort(custom)

	for _, name in custom do
		table.insert(names, name)
	end

	return names
end

--- Resolve a profile by name. `nil` when it does not exist.
function Config.buildProfile(config: types.SherpaConfig, name: string): types.BuildProfileConfig?
	if name == "dev" then
		return config.build.dev
	end
	if name == "prod" then
		return config.build.prod
	end
	return config.build.profiles[name]
end

--- Whether a profile name exists.
function Config.hasProfile(config: types.SherpaConfig, name: string): boolean
	return Config.buildProfile(config, name) ~= nil
end

return table.freeze(Config)
