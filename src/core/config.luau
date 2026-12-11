--!strict
-- Парсинг, валидация и нормализация `sherpa.toml`.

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
		errors.config(`секция [{path}] должна быть таблицей`)
	end
	return value :: Raw
end

local function optionalTable(value: any, path: string): Raw?
	if value == nil then
		return nil
	end
	if typeof(value) ~= "table" then
		errors.config(`секция [{path}] должна быть таблицей`)
	end
	return value :: Raw
end

local function expectString(value: any, path: string): string
	if type(value) ~= "string" then
		errors.config(`поле {path} должно быть строкой`)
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
		errors.config(`поле {path} должно быть числом`)
	end
	return value :: number
end

local function expectBoolean(value: any, path: string, default: boolean): boolean
	if value == nil then
		return default
	end
	if type(value) ~= "boolean" then
		errors.config(`поле {path} должно быть true или false`)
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
			errors.config("aliases: ключи и значения должны быть строками")
		end

		local name = key :: string
		if string.sub(name, 1, 1) == "@" then
			name = string.sub(name, 2)
		end
		result[name] = value :: string
	end

	return result
end

local function parseDefine(raw: any): { [string]: types.TomlScalar }
	local result: { [string]: types.TomlScalar } = {}
	local section = optionalTable(raw, "build.prod.define")
	if section == nil then
		return result
	end

	for key, value in section do
		local kind = type(value)
		if kind ~= "string" and kind ~= "number" and kind ~= "boolean" then
			errors.config(
				`build.prod.define.{key}: допустимы только строка, число или boolean`
			)
		end
		result[key] = value :: types.TomlScalar
	end

	return result
end

local function parseProject(raw: any): types.ProjectConfig
	local section = expectTable(raw, "project")
	local name = expectString(section.name, "project.name")
	if name == "" then
		errors.config("project.name не может быть пустым")
	end

	local runtime = expectString(section.runtime, "project.runtime")
	if not contains({ "roblox", "lune", "lute" }, runtime) then
		errors.config(
			`project.runtime: недопустимое значение "{runtime}" (ожидается roblox, lune или lute)`
		)
	end

	local allowed = RUNTIME_TARGETS[runtime]
	local target = optionalString(section.target, "project.target")
	if target == nil then
		target = DEFAULT_TARGET[runtime]
	end

	if target == nil or not contains(allowed, target) then
		errors.config(
			`project.target: для runtime "{runtime}" допустимы {table.concat(allowed, ", ")}, получено "{tostring(
				target
			)}"`
		)
	end

	local src = optionalString(section.src, "project.src") or "src"

	return {
		name = name,
		runtime = runtime :: types.Runtime,
		target = (target :: any) :: types.Target,
		src = src,
	}
end

local function parseEditor(raw: any): types.EditorConfig
	local section = optionalTable(raw, "editor")
	if section == nil then
		return { type = "none", nesting = true }
	end

	local editorType = optionalString(section.type, "editor.type") or "none"
	if not contains(EDITOR_TYPES, editorType) then
		errors.config(
			`editor.type: допустимы {table.concat(EDITOR_TYPES, ", ")}, получено "{editorType}"`
		)
	end

	return {
		type = editorType :: types.EditorType,
		nesting = expectBoolean(section.nesting, "editor.nesting", true),
	}
end

local function parseBuild(raw: any): types.BuildConfig
	local section = optionalTable(raw, "build")
	local dev = optionalTable(if section then section.dev else nil, "build.dev")
	local prod = optionalTable(if section then section.prod else nil, "build.prod")

	return {
		dev = {
			sourcemap = expectBoolean(if dev then dev.sourcemap else nil, "build.dev.sourcemap", true),
		},
		prod = {
			minify = expectBoolean(if prod then prod.minify else nil, "build.prod.minify", true),
			inline_constants = expectBoolean(
				if prod then prod.inline_constants else nil,
				"build.prod.inline_constants",
				true
			),
			define = parseDefine(if prod then prod.define else nil),
			output = optionalString(if prod then prod.output else nil, "build.prod.output"),
		},
	}
end

local function parseTest(raw: any): types.TestConfig?
	local section = optionalTable(raw, "test")
	if section == nil then
		return nil
	end

	local runner = expectString(section.runner, "test.runner")
	if not contains(TEST_RUNNERS, runner) then
		errors.config(`test.runner: допустимы {table.concat(TEST_RUNNERS, ", ")}, получено "{runner}"`)
	end

	return {
		runner = runner :: types.TestRunner,
		entrypoint = expectString(section.entrypoint, "test.entrypoint"),
	}
end

local function parseCheck(raw: any): types.CheckConfig
	local section = optionalTable(raw, "check")
	if section == nil then
		return { strict = true, format = true }
	end

	return {
		strict = expectBoolean(section.strict, "check.strict", true),
		format = expectBoolean(section.format, "check.format", true),
	}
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
				errors.config("tools.darklua.extra_rules должен быть массивом")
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

--- Разобрать текст `sherpa.toml`.
function Config.parse(text: string): types.SherpaConfig
	local ok, decoded = pcall(toml.deserialize, text)
	if not ok then
		errors.config(`не удалось разобрать sherpa.toml: {tostring(decoded)}`)
	end
	if typeof(decoded) ~= "table" then
		errors.config("sherpa.toml пуст или не содержит таблицы")
	end

	local raw = decoded :: Raw

	return {
		project = parseProject(raw.project),
		aliases = parseAliases(raw.aliases),
		editor = parseEditor(raw.editor),
		build = parseBuild(raw.build),
		test = parseTest(raw.test),
		check = parseCheck(raw.check),
		tools = parseTools(raw.tools),
	}
end

--- Прочитать и разобрать `sherpa.toml` по пути.
function Config.load(configPath: string): types.SherpaConfig
	local text = fsExtra.readFile(configPath)
	if text == nil then
		errors.config(`sherpa.toml не найден по пути {configPath}`)
	end
	return Config.parse(text :: string)
end

--- Порт dev-сервера Rojo по умолчанию.
function Config.rojoPort(config: types.SherpaConfig): number
	if config.tools.rojo and config.tools.rojo.port then
		return config.tools.rojo.port :: number
	end
	return 34872
end

return table.freeze(Config)
