-- Parsing, validation, and normalization of `sherpa.toml`.

const toml = require("@batteries/toml")
const errors = require("@utils/errors")
const fsExtra = require("@utils/fs_extra")
const types = require("@src/types")

const Config = {}

export type Raw = { [string]: unknown }

const RUNTIME_TARGETS: { [string]: { string } } = {
	roblox = { "game", "plugin", "package" },
	lune = { "general", "package" },
	lute = { "general", "package" },
}

const DEFAULT_TARGET: { [string]: string } = {
	roblox = "game",
	lune = "general",
	lute = "general",
}

--- Entrypoint used by `run`/`dev`/`build` when `project.entry` is not set.
const DEFAULT_ENTRY: { [string]: string } = {
	roblox = "src/main.server.luau",
	lune = "src/main.luau",
	lute = "src/main.luau",
}

const function defaultEntry(runtime: string, target: string): string
	if target == "package" then
		return "src/init.luau"
	end
	return DEFAULT_ENTRY[runtime] or "src/main.luau"
end

const EDITOR_TYPES: { string } = { "vscode", "zed", "neovim", "none" }
const TEST_RUNNERS: { string } = { "lune", "lute", "rocale" }

const function contains(list: { string }, value: string): boolean
	for _, item in list do
		if item == value then
			return true
		end
	end
	return false
end

const function expectTable(value: unknown, path: string): Raw
	if typeof(value) ~= "table" then
		errors.config(`section [{path}] must be a table`)
	end
	return value :: Raw
end

const function optionalTable(value: unknown, path: string): Raw?
	if value == nil then
		return nil
	end
	if typeof(value) ~= "table" then
		errors.config(`section [{path}] must be a table`)
	end
	return value :: Raw
end

const function expectString(value: unknown, path: string): string
	if type(value) ~= "string" then
		errors.config(`field {path} must be a string`)
	end
	return value :: string
end

const function optionalString(value: unknown, path: string): string?
	if value == nil then
		return nil
	end
	return expectString(value, path)
end

const function optionalNumber(value: unknown, path: string): number?
	if value == nil then
		return nil
	end
	if type(value) ~= "number" then
		errors.config(`field {path} must be a number`)
	end
	return value :: number
end

const function expectBoolean(value: unknown, path: string, default: boolean): boolean
	if value == nil then
		return default
	end
	if type(value) ~= "boolean" then
		errors.config(`field {path} must be true or false`)
	end
	return value :: boolean
end

const function parseAliases(raw: unknown): { [string]: string }
	const result: { [string]: string } = {}
	const section = optionalTable(raw, "aliases")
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

const function parseDefine(raw: unknown, path: string): { [string]: types.TomlScalar }
	const result: { [string]: types.TomlScalar } = {}
	const section = optionalTable(raw, path)
	if section == nil then
		return result
	end

	for key, value in section do
		const kind = type(value)
		if kind ~= "string" and kind ~= "number" and kind ~= "boolean" then
			errors.config(`{path}.{key}: only string, number or boolean values are allowed`)
		end
		result[key] = value :: types.TomlScalar
	end

	return result
end

--- Copy a define table (the parser must never hand out the defaults' own table).
const function copyDefine(source: { [string]: types.TomlScalar }): { [string]: types.TomlScalar }
	const result: { [string]: types.TomlScalar } = {}
	for key, value in source do
		result[key] = value
	end
	return result
end

--- Merge `override` over `base` (a profile's `define` only replaces the keys it names).
const function mergeDefine(
	base: { [string]: types.TomlScalar },
	override: { [string]: types.TomlScalar }
): { [string]: types.TomlScalar }
	const result = copyDefine(base)
	for key, value in override do
		result[key] = value
	end
	return result
end

const function parseProject(raw: unknown): types.ProjectConfig
	const section = expectTable(raw, "project")
	const name = string.match(expectString(section.name, "project.name"), "^%s*(.-)%s*$") or ""
	if name == "" then
		errors.config("project.name must not be empty")
	end
	if string.find(name, "%c") ~= nil then
		errors.config("project.name must not contain newlines or other control characters")
	end

	const runtime = expectString(section.runtime, "project.runtime")
	if not contains({ "roblox", "lune", "lute" }, runtime) then
		errors.config(`project.runtime: invalid value "{runtime}" (expected roblox, lune or lute)`)
	end

	const allowed = RUNTIME_TARGETS[runtime]
	local target = optionalString(section.target, "project.target")
	if target == nil then
		target = DEFAULT_TARGET[runtime]
	end

	if target == nil or not contains(allowed, target) then
		errors.config(
			`project.target: runtime "{runtime}" allows only {table.concat(allowed, ", ")}, got "{tostring(target)}"`
		)
	end

	const src = optionalString(section.src, "project.src") or "src"

	const entry = optionalString(section.entry, "project.entry") or defaultEntry(runtime, target :: string)
	if string.sub(entry, 1, 1) == "/" or (entry):match("^%a:[/\\]") then
		errors.config(`project.entry must be relative to the project root, got "{entry}"`)
	end

	return {
		name = name,
		runtime = runtime :: types.Runtime,
		target = target :: types.Target,
		src = src,
		entry = entry,
	}
end

const function parseEditor(raw: unknown): types.EditorConfig
	const section = optionalTable(raw, "editor")
	if section == nil then
		return { type = "none", nesting = true, extensions = true, tasks = true }
	end

	const editorType = optionalString(section.type, "editor.type") or "none"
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
const DEV_DEFAULTS: types.BuildProfileConfig = {
	minify = false,
	inline_constants = false,
	sourcemap = true,
	define = {},
	output = nil,
}

const PROD_DEFAULTS: types.BuildProfileConfig = {
	minify = true,
	inline_constants = true,
	sourcemap = false,
	define = {},
	output = nil,
}

--- Overlay one `[build.*]` section on a base profile.
const function overlayProfile(raw: unknown, path: string, base: types.BuildProfileConfig): types.BuildProfileConfig
	const section = optionalTable(raw, path)
	const result: types.BuildProfileConfig = {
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

	const output = optionalString(section.output, `{path}.output`)
	if output ~= nil then
		result.output = output
	end

	return result
end

--- Reserved names: they already exist as `[build.dev]` and `[build.prod]`.
const RESERVED_PROFILES = { dev = true, prod = true }

const function parseBuild(raw: unknown): types.BuildConfig
	const section = optionalTable(raw, "build")
	const devRaw = if section then section.dev else nil
	const prodRaw = if section then section.prod else nil
	const profilesRaw = optionalTable(if section then section.profiles else nil, "build.profiles")

	const dev = overlayProfile(devRaw, "build.dev", DEV_DEFAULTS)
	const prod = overlayProfile(prodRaw, "build.prod", PROD_DEFAULTS)
	const profiles: types.BuildProfilesConfig = {}

	if profilesRaw == nil then
		return { dev = dev, prod = prod, profiles = profiles }
	end

	const definitions: { [string]: Raw } = {}

	for name, value in profilesRaw do
		if type(name) ~= "string" then
			errors.config("build.profiles: profile names must be strings")
		end

		const profileName = name :: string
		if string.match(profileName, "^[%w_%-]+$") == nil then
			errors.config(`build.profiles."{profileName}": use letters, digits, "_" or "-" only`)
		end
		if RESERVED_PROFILES[profileName] then
			errors.config(`build.profiles.{profileName}: "[build.{profileName}]" already exists`)
		end

		definitions[profileName] = expectTable(value, `build.profiles.{profileName}`)
	end

	const visited: { [string]: boolean } = {}

	const function availableNames(): string
		const names: { string } = { "dev", "prod" }
		for name in definitions do
			table.insert(names, name :: string)
		end
		table.sort(names)
		return table.concat(names, ", ")
	end

	local function resolve(name: string): types.BuildProfileConfig
		const cached = profiles[name]
		if cached then
			return cached
		end

		if visited[name] then
			errors.config(`build.profiles.{name}: inherits cycle`)
		end

		const definition = definitions[name]
		if definition == nil then
			errors.config(`build.profiles.{name}: unknown profile (available: {availableNames()})`)
		end

		visited[name] = true

		const parent = optionalString(definition.inherits, `build.profiles.{name}.inherits`) or "prod"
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

		const resolved = overlayProfile(definition, `build.profiles.{name}`, base)
		profiles[name] = resolved
		visited[name] = nil

		return resolved
	end

	for name in definitions do
		resolve(name)
	end

	return { dev = dev, prod = prod, profiles = profiles }
end

const function parseTest(raw: unknown): types.TestConfig?
	const section = optionalTable(raw, "test")
	if section == nil then
		return nil
	end

	const runner = expectString(section.runner, "test.runner")
	if not contains(TEST_RUNNERS, runner) then
		errors.config(`test.runner: expected one of {table.concat(TEST_RUNNERS, ", ")}, got "{runner}"`)
	end

	return {
		runner = runner :: types.TestRunner,
		entrypoint = expectString(section.entrypoint, "test.entrypoint"),
	}
end

const function parseCheck(raw: unknown): types.CheckConfig
	const section = optionalTable(raw, "check")
	if section == nil then
		return { strict = true, format = true, lute = true }
	end

	return {
		strict = expectBoolean(section.strict, "check.strict", true),
		format = expectBoolean(section.format, "check.format", true),
		lute = expectBoolean(section.lute, "check.lute", true),
	}
end

const function parseStringList(value: unknown, path: string): { string }
	const result: { string } = {}
	if value == nil then
		return result
	end

	if typeof(value) ~= "table" then
		errors.config(`{path} must be an array of strings`)
	end

	for _, item in value :: { unknown } do
		if type(item) ~= "string" then
			errors.config(`{path} must contain strings only`)
		end
		table.insert(result, item :: string)
	end

	return result
end

const function positiveInteger(value: unknown, path: string): number?
	const number = optionalNumber(value, path)
	if number == nil then
		return nil
	end
	if number <= 0 or math.floor(number) ~= number then
		errors.config(`field {path} must be a positive integer`)
	end
	return number
end

const function nonNegativeInteger(value: unknown, path: string): number?
	const number = optionalNumber(value, path)
	if number == nil then
		return nil
	end
	if number < 0 or math.floor(number) ~= number then
		errors.config(`field {path} must be a non-negative integer`)
	end
	return number
end

const function positiveNumber(value: unknown, path: string): number?
	const number = optionalNumber(value, path)
	if number == nil then
		return nil
	end
	if number <= 0 then
		errors.config(`field {path} must be greater than zero`)
	end
	return number
end

const function parseLuaGlobals(raw: unknown): { [string]: types.TomlScalar }
	const section = expectTable(raw, "tools.rocale.lua_globals")
	const result: { [string]: types.TomlScalar } = {}

	for key, value in section do
		if type(key) ~= "string" then
			errors.config("tools.rocale.lua_globals: keys must be strings")
		end
		const kind = type(value)
		if kind ~= "string" and kind ~= "number" and kind ~= "boolean" then
			errors.config(`tools.rocale.lua_globals.{key}: only string, number or boolean values are allowed`)
		end

		const text = tostring(value)
		if string.find(key, ",", 1, true) or string.find(key, "=", 1, true) then
			errors.config(`tools.rocale.lua_globals.{key}: keys must not contain "," or "="`)
		end
		if string.find(text, ",", 1, true) then
			errors.config(`tools.rocale.lua_globals.{key}: values must not contain ","`)
		end

		result[key] = value :: types.TomlScalar
	end

	return result
end

--- `[tools.rocale]`: Open Cloud options forwarded to `rocale-cli run`.
const function parseRocale(raw: unknown): types.RocaleOptions
	const section = expectTable(raw, "tools.rocale")
	const options: types.RocaleOptions = {}

	options.universe_id = positiveInteger(section.universe_id, "tools.rocale.universe_id")
	options.place_id = positiveInteger(section.place_id, "tools.rocale.place_id")
	options.load_project = optionalString(section.load_project, "tools.rocale.load_project")
	options.load_place = optionalString(section.load_place, "tools.rocale.load_place")
	options.load_version = nonNegativeInteger(section.load_version, "tools.rocale.load_version")

	const loadOptions = (if options.load_project then 1 else 0)
		+ (if options.load_place then 1 else 0)
		+ (if options.load_version then 1 else 0)
	if loadOptions > 1 then
		errors.config("tools.rocale: set only one of load_project, load_place or load_version")
	end

	options.output = optionalString(section.output, "tools.rocale.output")
	options.timeout = positiveNumber(section.timeout, "tools.rocale.timeout")
	options.poll_interval = positiveNumber(section.poll_interval, "tools.rocale.poll_interval")
	options.binary_output = optionalString(section.binary_output, "tools.rocale.binary_output")
	if section.lua_globals ~= nil then
		options.lua_globals = parseLuaGlobals(section.lua_globals)
	end
	if section.verbose ~= nil then
		options.verbose = expectBoolean(section.verbose, "tools.rocale.verbose", false)
	end

	return options
end

--- `[tasks]`: `name = "command"` or `name = { cmd = "...", watch = ["..."] }`.
const function parseTasks(raw: unknown): types.TasksConfig
	const section = optionalTable(raw, "tasks")
	const result: types.TasksConfig = {}
	if section == nil then
		return result
	end

	for name, value in section do
		if type(name) ~= "string" then
			errors.config("tasks: task names must be strings")
		end

		const taskName = name :: string
		if string.match(taskName, "^[%w_%-%.]+$") == nil then
			errors.config(`tasks."{taskName}": use letters, digits, "_", "-" or "." only`)
		end

		if type(value) == "string" then
			const cmd = string.match(value :: string, "^%s*(.-)%s*$") or ""
			if cmd == "" then
				errors.config(`tasks.{taskName}: the command must not be empty`)
			end
			result[taskName] = { cmd = cmd, watch = {} }
		elseif typeof(value) == "table" then
			const definition = value :: Raw
			const cmd = expectString(definition.cmd, `tasks.{taskName}.cmd`)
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

const HOOK_NAMES = { "pre_build", "post_build", "pre_check", "pre_test" }

--- `[hooks]`: task names to run around `build`, `check` and `test`.
const function parseHooks(raw: unknown, tasks: types.TasksConfig): types.HooksConfig
	const result: types.HooksConfig = { pre_build = {}, post_build = {}, pre_check = {}, pre_test = {} }
	const section = optionalTable(raw, "hooks")
	if section == nil then
		return result
	end

	for key, value in section do
		if type(key) ~= "string" or not contains(HOOK_NAMES, key :: string) then
			errors.config(`hooks: unknown hook "{tostring(key)}" (expected {table.concat(HOOK_NAMES, ", ")})`)
		end

		const names = parseStringList(value, `hooks.{key}`)
		for _, taskName in names do
			if tasks[taskName] == nil then
				const available: { string } = {}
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

const function parseTools(raw: unknown, test: types.TestConfig?): types.ToolOverrides
	const section = optionalTable(raw, "tools")
	if section == nil then
		if test ~= nil and test.runner == "rocale" then
			errors.config('[test].runner = "rocale" requires a [tools.rocale] section')
		end
		return {}
	end

	const result: types.ToolOverrides = {}

	const stylua = optionalTable(section.stylua, "tools.stylua")
	if stylua then
		const options: types.StyluaOptions = {}

		const columnWidth = optionalNumber(stylua.column_width, "tools.stylua.column_width")
		if columnWidth then
			options.column_width = columnWidth
		end

		const lineEndings = optionalString(stylua.line_endings, "tools.stylua.line_endings")
		if lineEndings then
			options.line_endings = lineEndings
		end

		const indentType = optionalString(stylua.indent_type, "tools.stylua.indent_type")
		if indentType then
			options.indent_type = indentType
		end

		const indentWidth = optionalNumber(stylua.indent_width, "tools.stylua.indent_width")
		if indentWidth then
			options.indent_width = indentWidth
		end

		const quoteStyle = optionalString(stylua.quote_style, "tools.stylua.quote_style")
		if quoteStyle then
			options.quote_style = quoteStyle
		end

		const callParentheses = optionalString(stylua.call_parentheses, "tools.stylua.call_parentheses")
		if callParentheses then
			options.call_parentheses = callParentheses
		end

		const collapseSimple =
			optionalString(stylua.collapse_simple_statement, "tools.stylua.collapse_simple_statement")
		if collapseSimple then
			options.collapse_simple_statement = collapseSimple
		end

		result.stylua = options
	end

	const darklua = optionalTable(section.darklua, "tools.darklua")
	if darklua then
		const extra: { types.TomlValue } = {}
		if darklua.extra_rules ~= nil then
			if typeof(darklua.extra_rules) ~= "table" then
				errors.config("tools.darklua.extra_rules must be an array")
			end
			for _, rule in darklua.extra_rules :: { unknown } do
				table.insert(extra, rule :: types.TomlValue)
			end
		end
		result.darklua = { extra_rules = extra }
	end

	const rojo = optionalTable(section.rojo, "tools.rojo")
	if rojo then
		result.rojo = { port = optionalNumber(rojo.port, "tools.rojo.port") }
	end

	const rocale = section.rocale
	if rocale ~= nil then
		if test == nil or test.runner ~= "rocale" then
			errors.config('[tools.rocale] requires [test] with runner = "rocale"')
		end
		result.rocale = parseRocale(rocale)
	elseif test ~= nil and test.runner == "rocale" then
		errors.config('[test].runner = "rocale" requires a [tools.rocale] section')
	end

	return result
end

--- `[plugins.<name>]`: plugin-owned tables. Only the outer shape is validated.
const function parsePlugins(raw: unknown): types.PluginsConfig
	const section = optionalTable(raw, "plugins")
	const result: types.PluginsConfig = {}
	if section == nil then
		return result
	end

	for name, value in section do
		if type(name) ~= "string" then
			errors.config("plugins: plugin names must be strings")
		end
		if typeof(value) ~= "table" then
			errors.config(`plugins.{name}: expected a table`)
		end
		result[name :: string] = value :: { [string]: types.TomlValue }
	end

	return result
end

--- Parse the contents of `sherpa.toml`.
function Config.parse(text: string): types.SherpaConfig
	const ok, decoded = pcall(toml.deserialize, text)
	if not ok then
		errors.config(`failed to parse sherpa.toml: {tostring(decoded)}`)
	end
	if typeof(decoded) ~= "table" then
		errors.config("sherpa.toml is empty or contains no table")
	end

	const raw = decoded :: Raw
	const tasks = parseTasks(raw.tasks)
	const project = parseProject(raw.project)
	const test = parseTest(raw.test)

	if test ~= nil and test.runner == "rocale" and project.runtime ~= "roblox" then
		errors.config('[test].runner = "rocale" is only supported for the roblox runtime')
	end

	return {
		project = project,
		aliases = parseAliases(raw.aliases),
		editor = parseEditor(raw.editor),
		build = parseBuild(raw.build),
		tasks = tasks,
		hooks = parseHooks(raw.hooks, tasks),
		test = test,
		check = parseCheck(raw.check),
		tools = parseTools(raw.tools, test),
		plugins = parsePlugins(raw.plugins),
	}
end

--- Read and parse `sherpa.toml` at the given path.
function Config.load(configPath: string): types.SherpaConfig
	const text = fsExtra.readFile(configPath)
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
	const names: { string } = { "dev", "prod" }

	const custom: { string } = {}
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
