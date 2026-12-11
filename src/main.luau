--!strict
-- Точка входа sherpa: разбор `process.args`, роутинг подкоманд, единый перехват ошибок.

local process = require("@lute/process")

local args = require("@utils/args")
local build = require("@commands/build")
local check = require("@commands/check")
local ci = require("@commands/ci")
local context = require("@core/context")
local create = require("@commands/create")
local dev = require("@commands/dev")
local doctor = require("@commands/doctor")
local errors = require("@utils/errors")
local hooks = require("@commands/hooks")
local pkg = require("@commands/pkg")
local sync = require("@commands/sync")
local test = require("@commands/test")
local ui = require("@utils/ui")
local version = require("@src/version")

local Main = {}

local HELP = table.concat({
	`{version.name} {version.version} — оркестратор Luau/Roblox-проектов`,
	"",
	"Использование: sherpa <команда> [аргументы]",
	"",
	"Команды:",
	"  init                 создать проект (интерактивный мастер)",
	"  sync                 сгенерировать конфиги и настройки IDE",
	"  dev                  dev-режим: cold start + rojo serve + вотчер src/",
	"  build [--dev]        разовая сборка (prod по умолчанию)",
	"  check                stylua --check + luau-lsp analyze",
	"  test [-- args...]    запустить тесты через раннер из sherpa.toml",
	"  ci                   fail-fast пайплайн: pesde install → sync → check → test → build",
	"  doctor               диагностика окружения",
	"  hooks install        установить pre-commit хук",
	"  hooks uninstall      удалить pre-commit хук",
	"  add <pkg>            проброс в pesde add + sync",
	"  install              проброс в pesde install + sync",
	"  upgrade              проброс в pesde upgrade + sync",
	"",
	"Флаги:",
	"  --version            показать версию",
	"  --help               эта справка",
	"  --no-color           без ANSI-цветов (или переменная NO_COLOR)",
	"  --force              для init: перезаписать sherpa.toml",
	"  --yes                для init: без вопросов, значения по умолчанию",
	"  --name= <runtime=> <target=> <editor=>   для init без интерактива",
	"  --force-rojo         для sync: перегенерировать default.project.json",
}, "\n")

--- Напечатать справку.
function Main.help()
	print(HELP)
end

local function runHooks(parsed: args.ParsedArgs): number
	local action = parsed.positionals[1] or "install"
	local project = context.discover()

	if action == "install" then
		hooks.install(project)
		return 0
	end

	if action == "uninstall" then
		hooks.uninstall(project)
		return 0
	end

	errors.usage(
		`hooks: неизвестное действие "{action}" (ожидается install или uninstall)`
	)
	return 2
end

--- Выполнить подкоманду и вернуть код возврата.
function Main.dispatch(parsed: args.ParsedArgs): number
	local command = parsed.command

	if command == "init" then
		create.run({
			force = args.isTrue(parsed, "force"),
			directory = parsed.positionals[1],
			name = args.value(parsed, "name"),
			runtime = args.value(parsed, "runtime"),
			target = args.value(parsed, "target"),
			editor = args.value(parsed, "editor"),
			yes = args.isTrue(parsed, "yes"),
		})
		return 0
	end

	if command == "sync" then
		sync.run(context.discover(), { forceRojo = args.isTrue(parsed, "force-rojo") })
		return 0
	end

	if command == "dev" then
		dev.run(context.discover())
		return 0
	end

	if command == "build" then
		build.run(context.discover(), if args.isTrue(parsed, "dev") then "dev" else "prod")
		return 0
	end

	if command == "check" then
		return check.run(context.discover())
	end

	if command == "test" then
		return test.run(context.discover(), parsed.passthrough)
	end

	if command == "ci" then
		return ci.run(context.discover())
	end

	if command == "doctor" then
		return doctor.run(context.discover())
	end

	if command == "hooks" then
		return runHooks(parsed)
	end

	if command == "add" or command == "install" or command == "upgrade" then
		return pkg.run(context.discover(), command, parsed.positionals)
	end

	errors.usage(`неизвестная команда "{tostring(command)}". Запустите 'sherpa --help'.`)
	return 2
end

--- Точка входа: возвращает код возврата, никогда не бросает.
---
--- `argv` — аргументы без имени исполняемого файла.
function Main.run(argv: { string }): number
	local parsed = args.parse(argv)

	if parsed.flags["no-color"] ~= nil or process.env.NO_COLOR ~= nil then
		ui.setColor(false)
	end

	if args.isTrue(parsed, "version") then
		print(`{version.name} {version.version}`)
		return 0
	end

	if parsed.command == nil or parsed.command == "help" or args.isTrue(parsed, "help") then
		Main.help()
		return 0
	end

	local ok, result = xpcall(function()
		return Main.dispatch(parsed)
	end, function(err)
		return err
	end)

	if not ok then
		local message, code = errors.describe(result)
		ui.error(message)
		return code
	end

	return result or 0
end

process.exit(Main.run((function()
	local argv = table.clone(process.args)
	-- Lute кладёт путь к скрипту/бинарнику первым элементом.
	table.remove(argv, 1)
	return argv
end)()))
