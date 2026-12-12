--!strict
-- sherpa entry point: parses `process.args`, routes subcommands, funnels errors through one handler.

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
local run = require("@commands/run")
local sync = require("@commands/sync")
local test = require("@commands/test")
local ui = require("@utils/ui")
local version = require("@src/version")

local Main = {}

export type CommandDoc = {
	--- Short syntax shown in the command list, without the `sherpa` prefix.
	usage: string,
	--- One-line description shown in the command list.
	summary: string,
	--- Longer description shown by `sherpa help <command>`; falls back to `summary`.
	details: string?,
}

local COMMANDS: { [string]: CommandDoc } = {
	init = {
		usage = "init [dir]",
		summary = "create a project (presets or the interactive wizard)",
		details = "Runs the wizard and writes `sherpa.toml`, the `src/` tree, the starter test, `rokit.toml`, configs and IDE settings, then installs the pinned toolchain with `rokit install`. Pass `--yes` to skip every prompt and use defaults, `--preset=<name>` to pick a ready-made layout, `--no-install` to leave installation to CI.",
	},
	sync = {
		usage = "sync",
		summary = "generate configs and IDE settings",
		details = "Regenerates `.luaurc` (with the runtime typedef aliases), `stylua.toml`, `default.project.json`, `.sherpa/` profiles, `rokit.toml`, `pesde.toml`, `.gitignore` entries, `.vscode/settings.json`, `.vscode/extensions.json` and `.vscode/tasks.json` from `sherpa.toml`.",
	},
	dev = {
		usage = "dev",
		summary = "dev mode: rojo serve + src/ watcher, or rerun the entrypoint",
		details = "Roblox: clean rebuild, `rojo serve` and a `src/` watcher. Lune and Lute: the entrypoint runs and re-runs on every change. Stops on Ctrl+C.",
	},
	build = {
		usage = "build [--dev]",
		summary = "one-shot build (prod profile by default)",
		details = "Runs darklua over `src/` into `.sherpa/dist`. The prod profile also produces `build.prod.output` with the runtime's own tool: `rojo build`, `lune build` or `lute compile`.",
	},
	run = {
		usage = "run [-- args...]",
		summary = "run the entrypoint once (Lune and Lute)",
		details = "Executes `project.entry` with `lune run` or `lute run`; everything after `--` is forwarded to the script.",
	},
	check = {
		usage = "check",
		summary = "stylua --check + luau-lsp analyze (+ lute check/lint)",
		details = "Refreshes generated configs when needed, then runs the formatting and type-checking gates. On the `lute` runtime it also runs `lute check` and `lute lint` (`[check].lute`).",
	},
	["test"] = {
		usage = "test [-- args...]",
		summary = "run tests through the runner from sherpa.toml",
		details = "Executes the `[test]` section entrypoint with the configured runner; everything after `--` is forwarded to it.",
	},
	ci = {
		usage = "ci",
		summary = "fail-fast pipeline: pesde install -> sync -> check -> test -> build",
		details = "Runs every stage in order and stops at the first failure; meant for CI jobs.",
	},
	doctor = {
		usage = "doctor [--fix]",
		summary = "environment diagnostics",
		details = "Checks the toolchain the preset needs, the Rojo Studio plugin, runtime typedefs, generated configs and the project state hash. `--fix` runs `rokit install` and `sync` first, then reports.",
	},
	hooks = {
		usage = "hooks install|uninstall",
		summary = "install or remove the pre-commit hook",
		details = "Manages the `sherpa` block inside `.git/hooks/pre-commit` without touching the rest of the hook.",
	},
	add = {
		usage = "add <pkg>",
		summary = "pass-through to pesde add, then sync",
		details = "Runs `pesde add <pkg>` with the terminal attached, then refreshes generated configs and `sourcemap.json`.",
	},
	install = {
		usage = "install",
		summary = "pass-through to pesde install, then sync",
		details = "Runs `pesde install` with the terminal attached, then refreshes generated configs and `sourcemap.json`.",
	},
	upgrade = {
		usage = "upgrade",
		summary = "pass-through to pesde upgrade, then sync",
		details = "Runs `pesde upgrade` with the terminal attached, then refreshes generated configs and `sourcemap.json`.",
	},
	help = {
		usage = "help [command]",
		summary = "print help, or help for a single command",
		details = "Same as `--help`; with a command name it prints that command's syntax and description.",
	},
}

--- Commands in the order they are listed by `sherpa help`.
local COMMAND_ORDER = {
	"init",
	"sync",
	"dev",
	"build",
	"run",
	"check",
	"test",
	"ci",
	"doctor",
	"hooks",
	"add",
	"install",
	"upgrade",
	"help",
}

type FlagDoc = {
	flag: string,
	text: string,
}

local FLAGS: { FlagDoc } = {
	{ flag = "--version", text = "print the version" },
	{ flag = "--help", text = "print this help" },
	{ flag = "--no-color", text = "disable ANSI colors (or set NO_COLOR)" },
	{ flag = "--force", text = "for init: overwrite sherpa.toml" },
	{ flag = "--yes", text = "for init: no prompts, use defaults" },
	{ flag = "--preset=<name>", text = "for init: roblox-game, roblox-plugin, roblox-package, lune-app, ..." },
	{ flag = "--name=<name>", text = "for init: project name" },
	{ flag = "--runtime=<runtime>", text = "for init: roblox, lune or lute" },
	{ flag = "--target=<target>", text = "for init: runtime-specific target" },
	{ flag = "--test=<runner>", text = "for init: lute, lune, rocale or none" },
	{ flag = "--editor=<editor>", text = "for init: vscode or none" },
	{ flag = "--no-install", text = "for init: skip 'rokit install'" },
	{ flag = "--fix", text = "for doctor: install the toolchain and re-sync first" },
	{ flag = "--force-rojo", text = "for sync: regenerate default.project.json" },
}

local function pad(text: string, width: number): string
	return text .. string.rep(" ", math.max(width - #text, 0))
end

local function renderCommands(): { string }
	local lines = { "Commands:" }
	local width = 0
	for _, command in COMMANDS do
		width = math.max(width, #command.usage)
	end

	for _, name in COMMAND_ORDER do
		local command = COMMANDS[name]
		table.insert(lines, `  {pad(command.usage, width)}  {command.summary}`)
	end

	return lines
end

local function renderFlags(): { string }
	local lines = { "Flags:" }
	local width = 0
	for _, flag in FLAGS do
		width = math.max(width, #flag.flag)
	end

	for _, flag in FLAGS do
		table.insert(lines, `  {pad(flag.flag, width)}  {flag.text}`)
	end

	return lines
end

local function renderHelp(): string
	local lines = {
		`{version.name} {version.version} - a Luau/Roblox project orchestrator`,
		"",
		"Usage: sherpa <command> [arguments]",
		"",
	}
	for _, line in renderCommands() do
		table.insert(lines, line)
	end
	table.insert(lines, "")
	for _, line in renderFlags() do
		table.insert(lines, line)
	end
	table.insert(lines, "")
	table.insert(lines, "Run 'sherpa help <command>' for details on a single command.")

	return table.concat(lines, "\n")
end

local function renderTopic(name: string): string
	local command = COMMANDS[name]
	local lines = {
		`sherpa {command.usage}`,
		"",
		command.details or command.summary,
	}

	return table.concat(lines, "\n")
end

--- Print the general help, or help for a single command. Returns the exit code.
function Main.help(topic: string?): number
	if topic == nil or topic == "" then
		print(renderHelp())
		return 0
	end

	if COMMANDS[topic] == nil then
		ui.error(`help: unknown command "{topic}". Run 'sherpa help' to list commands.`)
		return 2
	end

	print(renderTopic(topic))
	return 0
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

	errors.usage(`hooks: unknown action "{action}" (expected install or uninstall)`)
	return 2
end

--- Run a subcommand and return its exit code.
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
			preset = args.value(parsed, "preset"),
			test = args.value(parsed, "test"),
			yes = args.isTrue(parsed, "yes"),
			noInstall = args.isTrue(parsed, "no-install"),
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

	if command == "run" then
		return run.run(context.discover(), parsed.passthrough)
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
		return doctor.run(context.discover(), { fix = args.isTrue(parsed, "fix") })
	end

	if command == "hooks" then
		return runHooks(parsed)
	end

	if command == "add" or command == "install" or command == "upgrade" then
		return pkg.run(context.discover(), command, parsed.positionals)
	end

	errors.usage(`unknown command "{tostring(command)}". Run 'sherpa help' to list commands.`)
	return 2
end

--- Entry point: returns the exit code, never throws.
---
--- `argv` holds the arguments without the executable name.
function Main.run(argv: { string }): number
	local parsed = args.parse(argv)

	if parsed.flags["no-color"] ~= nil or process.env.NO_COLOR ~= nil then
		ui.setColor(false)
	end

	if args.isTrue(parsed, "version") then
		print(`{version.name} {version.version}`)
		return 0
	end

	if parsed.command == nil then
		return Main.help(nil)
	end

	if parsed.command == "help" or args.isTrue(parsed, "help") then
		local topic = if parsed.command ~= "help" then parsed.command else parsed.positionals[1]
		return Main.help(topic)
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
	-- Lute puts the script/binary path first.
	table.remove(argv, 1)
	return argv
end)()))
