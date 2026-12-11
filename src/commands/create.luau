--!strict
-- `sherpa init`: интерактивный мастер создания проекта.

local path = require("@std/path")
local process = require("@lute/process")

local context = require("@core/context")
local errors = require("@utils/errors")
local fsExtra = require("@utils/fs_extra")
local git = require("@tools/git")
local runner = require("@tools/runner")
local pesdeGenerator = require("@generators/pesde")
local rokitGenerator = require("@generators/rokit")
local sync = require("@commands/sync")
local templates = require("@templates/templates")
local tomlWriter = require("@utils/toml_writer")
local types = require("@src/types")
local ui = require("@utils/ui")

local Init = {}

export type Options = {
	force: boolean?,
	directory: string?,
	name: string?,
	runtime: string?,
	target: string?,
	editor: string?,
	yes: boolean?,
}

local RUNTIME_LABELS: { string } = {
	"roblox — игра/плагин/пакет",
	"lune — CLI/скрипты на Lune",
	"lute — утилиты на Lute",
}

local RUNTIMES: { types.Runtime } = { "roblox", "lune", "lute" }

local function targetsFor(runtime: types.Runtime): { types.Target }
	if runtime == "roblox" then
		return { "game", "plugin", "package" }
	end
	return { "general", "package" }
end

local function targetLabels(runtime: types.Runtime): { string }
	local labels: { string } = {}
	for _, target in targetsFor(runtime) do
		table.insert(labels, target)
	end
	return labels
end

local function configTable(
	name: string,
	runtime: types.Runtime,
	target: types.Target,
	editorType: string
): { [string]: types.TomlValue }
	local aliases: { [string]: types.TomlValue } = {}
	if runtime == "roblox" then
		aliases.shared = "src/shared"
		if target == "game" then
			aliases.server = "src/server"
			aliases.client = "src/client"
		end
	end

	return {
		project = {
			name = name,
			runtime = runtime,
			target = target,
			src = "src",
		},
		aliases = aliases,
		editor = {
			type = editorType,
			nesting = true,
		},
		build = {
			dev = { sourcemap = true },
			prod = {
				minify = true,
				inline_constants = true,
				define = { DEV = false },
			},
		},
		check = {
			strict = true,
			format = true,
		},
	}
end

local function defaultName(root: string): string
	local base = path.basename(root)
	if base == nil or base == "" or base == "." then
		return "my-project"
	end
	return base
end

local function scaffold(ctx: types.ProjectContext, runtime: types.Runtime, target: types.Target): { string }
	local written: { string } = {}
	local files = templates.get(runtime, target)

	for relative, content in files do
		fsExtra.writeFile(context.pathOf(ctx, relative), content)
		table.insert(written, relative)
	end

	table.sort(written)
	return written
end

local function ensurePesde(ctx: types.ProjectContext): boolean
	local target = context.pathOf(ctx, "pesde.toml")
	if fsExtra.isFile(target) then
		return false
	end

	fsExtra.writeFile(target, pesdeGenerator.generate(ctx.config))

	return true
end

local function ensureRokit(ctx: types.ProjectContext): boolean
	local target = context.pathOf(ctx, "rokit.toml")
	if fsExtra.isFile(target) then
		return false
	end

	fsExtra.writeFile(target, rokitGenerator.generate())
	return true
end

local function initGit(ctx: types.ProjectContext)
	if not git.available() then
		ui.warn(
			"git не найден в PATH — инициализация репозитория пропущена"
		)
		return
	end

	if not git.isRepo(ctx.root) then
		git.init(ctx.root)
	end

	if not git.identityConfigured(ctx.root) then
		ui.warn("git identity не настроена; пропускаю первый коммит.")
		return
	end

	git.addAll(ctx.root)
	git.commit(ctx.root, "chore: init project with sherpa")
end

local function runtimeFrom(value: string?): types.Runtime?
	if value == nil then
		return nil
	end
	for _, runtime in RUNTIMES do
		if runtime == value then
			return runtime
		end
	end
	return nil
end

local function targetFrom(runtime: types.Runtime, value: string?): types.Target?
	if value == nil then
		return nil
	end
	for _, target in targetsFor(runtime) do
		if target == value then
			return target
		end
	end
	return nil
end

--- Запустить мастер.
function Init.run(options: Options?)
	local opts: Options = options or {}
	local directory = if options and options.directory then options.directory else process.cwd()
	local root = path.format(path.resolve(directory))

	fsExtra.ensureDir(root)

	local configPath = path.format(path.join(root, context.configFileName))
	if fsExtra.isFile(configPath) and not opts.force and not opts.yes then
		if not ui.confirm("sherpa.toml уже существует. Перезаписать?", false) then
			ui.info("отменено")
			return
		end
	end

	ui.header("Создание проекта sherpa")

	local name = opts.name
	if name == nil or name == "" then
		if opts.yes then
			name = defaultName(root)
		else
			local answer = ui.question(`Имя проекта [{defaultName(root)}]: `)
			name = if answer == "" then defaultName(root) else answer
		end
	end

	local runtime = runtimeFrom(opts.runtime)
	if runtime == nil then
		if opts.runtime ~= nil then
			errors.usage(`init: неизвестный runtime "{opts.runtime}"`)
		end

		if opts.yes then
			runtime = "roblox"
		else
			runtime = RUNTIMES[ui.select("Рантайм", RUNTIME_LABELS, 1)]
		end
	end
	local selectedRuntime = runtime :: types.Runtime

	local target = targetFrom(selectedRuntime, opts.target)
	if target == nil then
		if opts.target ~= nil then
			errors.usage(`init: таргет "{opts.target}" недоступен для runtime "{selectedRuntime}"`)
		end

		if opts.yes then
			target = targetsFor(selectedRuntime)[1]
		else
			target = targetsFor(selectedRuntime)[ui.select("Таргет", targetLabels(selectedRuntime), 1)]
		end
	end
	local selectedTarget = target :: types.Target

	local editorType = opts.editor
	if editorType == nil then
		local suggestsVscode = runner.which("code") ~= nil or fsExtra.isDir(path.format(path.join(root, ".vscode")))
		if opts.yes then
			editorType = if suggestsVscode then "vscode" else "none"
		else
			editorType = if ui.select("Редактор", { "vscode", "none" }, if suggestsVscode then 1 else 2)
					== 1
				then "vscode"
				else "none"
		end
	end

	fsExtra.writeFile(
		configPath,
		tomlWriter.encode(configTable(name :: string, selectedRuntime, selectedTarget, editorType :: string))
	)

	local ctx = context.create(root)
	local written = scaffold(ctx, selectedRuntime, selectedTarget)

	if ensurePesde(ctx) then
		table.insert(written, "pesde.toml")
	end

	if ensureRokit(ctx) then
		table.insert(written, "rokit.toml")
	end

	ui.ok(`созданы файлы: {table.concat(written, ", ")}`)

	sync.run(ctx, { silent = false })

	initGit(ctx)

	ui.newline()
	ui.ok(`проект "{name}" готов (runtime: {selectedRuntime}, target: {selectedTarget})`)
end

return table.freeze(Init)
