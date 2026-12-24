-- sherpa entry point: parses `process.args`, routes subcommands, funnels errors through one handler.

const process = require("@lute/process")

const args = require("@utils/args")
const build = require("@commands/build")
const check = require("@commands/check")
const ci = require("@commands/ci")
const completionsCommand = require("@commands/completions")
const config = require("@core/config")
const context = require("@core/context")
const create = require("@commands/create")
const dev = require("@commands/dev")
const doctor = require("@commands/doctor")
const errors = require("@utils/errors")
const external = require("@core/external")
const hooks = require("@commands/hooks")
const metadata = require("@core/metadata")
const metadataCommand = require("@commands/metadata")
const pkg = require("@commands/pkg")
const run = require("@commands/run")
const runner = require("@tools/runner")
const schemaCommand = require("@commands/schema")
const sync = require("@commands/sync")
const suggest = require("@utils/suggest")
const task = require("@commands/task")
const test = require("@commands/test")
const types = require("@src/types")
const ui = require("@utils/ui")
const version = require("@src/version")

const Main = {}

--- Directories searched for `sherpa-<name>` plugins, most specific first.
const function externalDirs(): { string }
	const root = context.findRoot()
	if root == nil then
		return {}
	end

	return { external.binDir(root) }
end

--- Index in `argv` of the subcommand token, so an external command gets its arguments verbatim.
const function commandIndex(argv: { string }, command: string): number?
	for index, token in argv do
		if token == command then
			return index
		end
	end
	return nil
end

--- Arguments after the subcommand token, preserving the raw form for pass-through commands.
const function commandArguments(argv: { string }?, command: string): { string }
	if argv == nil then
		return {}
	end
	const index = commandIndex(argv :: { string }, command)
	if index == nil then
		return {}
	end
	const result: { string } = {}
	for position = (index :: number) + 1, #(argv :: { string }) do
		const token = (argv :: { string })[position]
		if token ~= "--no-color" and string.sub(token, 1, 11) ~= "--no-color=" then
			table.insert(result, token)
		end
	end
	return result
end

export type CommandDoc = {
	--- Short syntax shown in the command list, without the `sherpa` prefix.
	usage: string,
	--- One-line description shown in the command list.
	summary: string,
	--- Longer description shown by `sherpa help <command>`; falls back to `summary`.
	details: string?,
}

const COMMANDS: { [string]: CommandDoc } = {
	init = {
		usage = "init [dir]",
		summary = "create a project (presets or the interactive wizard)",
		details = "Runs the wizard and writes `sherpa.toml`, the `src/` tree, the starter test, `rokit.toml`, configs and IDE settings, then installs the pinned toolchain with `rokit install`. The interactive wizard can install shell completions for the detected shell; pass `--yes` to skip every prompt (including that one) and use defaults, `--preset=<name>` to pick a ready-made layout, `--no-install` to leave installation to CI.",
	},
	sync = {
		usage = "sync",
		summary = "generate configs and IDE settings",
		details = "Regenerates `.luaurc` (with the runtime typedef aliases), `stylua.toml`, `default.project.json`, `.sherpa/` profiles, `rokit.toml`, `pesde.toml`, `.gitignore` entries, `.vscode/settings.json`, `.vscode/extensions.json` and `.vscode/tasks.json` from `sherpa.toml`. For VS Code, `editor.nesting` nests `rokit.toml`, `.gitignore` and `sourcemap.json` under `sherpa.toml` and hides `.vscode` and `.sherpa` in the Explorer.",
	},
	dev = {
		usage = "dev [--profile=<name>]",
		summary = "dev mode: rojo serve + src/ watcher, or rerun the entrypoint",
		details = "Roblox: clean rebuild, `rojo serve` and a `src/` watcher. Lune and Lute: the entrypoint runs and re-runs on every change. `pre_build` hooks run at cold start, and tasks with `watch` globs run before the rebuild of the batch that touched their files. Stops on Ctrl+C.",
	},
	build = {
		usage = "build [--profile=<name>] [--dev]",
		summary = "one-shot build with a build profile",
		details = "Uses `prod` by default; `--profile=<name>` picks `dev`, `prod` or a `[build.profiles.<name>]`. Roblox: darklua over `src/` into `.sherpa/dist`, then `rojo build` into the profile's `output`. Lune and Lute: the profile's `output` is produced by `lune build` or `lute compile`.",
	},
	task = {
		usage = "task <name> [-- args...]",
		summary = "run a [tasks] entry, or list the tasks",
		details = "Runs the command line of `[tasks].<name>` through the platform shell from the project root; everything after `--` is appended to it. Without a name it lists the tasks and the `[hooks]` that use them.",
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
		details = "Executes the `[test]` section entrypoint with the configured runner. `rocale` uses Open Cloud through `rocale-cli`: its launch options come from `[tool_options.rocale]`, the API key from `ROBLOX_API_KEY` (or `--apiKey`), and everything after `--` is forwarded to the runner.",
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
		usage = "add [pkg|tool] <args...>",
		summary = "add a pesde package or a rokit tool, then sync",
		details = "Runs `pesde add` for `pkg` (the default when the selector is omitted) or `rokit add` for `tool`, then refreshes generated configs, `sherpa.toml` and `sourcemap.json`.",
	},
	install = {
		usage = "install [pkg|tool] [args...]",
		summary = "install pesde packages or rokit tools, then sync",
		details = "Runs `pesde install` for `pkg` (the default) or `rokit install --no-trust-check` for `tool`, then refreshes generated configs and `sourcemap.json`.",
	},
	update = {
		usage = "update [pkg|tool] [args...]",
		summary = "update pesde packages or rokit tools, then sync",
		details = "Runs `pesde update` for `pkg` (the default) or `rokit update` for `tool`, then refreshes generated configs and `sourcemap.json`.",
	},
	remove = {
		usage = "remove [pkg|tool] <args...>",
		summary = "remove a pesde package or a rokit tool, then sync",
		details = "Runs `pesde remove` for `pkg` or removes the pin from `[tools]`/`rokit.toml` for `tool`. `pkg` is the default when the selector is omitted.",
	},
	metadata = {
		usage = "metadata [--format-version=1]",
		summary = "print normalized project metadata as JSON",
		details = "Prints the resolved config, build profiles, raw `[plugins.<name>]` tables and absolute derived paths. `--format-version=1` is the current contract; external subcommands receive the same data through `SHERPA_*` environment variables.",
	},
	schema = {
		usage = "schema",
		summary = "print the JSON Schema for sherpa.toml",
		details = "Prints the Draft-07 JSON Schema for `sherpa.toml` to stdout. `sherpa sync` writes the same schema to `.sherpa/sherpa.schema.json`; new projects reference it with a `#:schema` directive, and VS Code configures the Even Better TOML association during sync.",
	},
	completions = {
		usage = "completions <bash|zsh|fish|powershell>",
		summary = "print a shell completion script",
		details = "Prints a completion script for bash, zsh, fish or PowerShell to stdout. The scripts complete built-in commands, their flags, dependency selectors, presets and runners, and query the project for `[tasks]` and `[build.profiles]` names.",
	},
	help = {
		usage = "help [command]",
		summary = "print help, or help for a single command",
		details = "Same as `--help`; with a command name it prints that command's syntax and description.",
	},
}

--- Commands in the order they are listed by `sherpa help`.
const COMMAND_ORDER = {
	"init",
	"sync",
	"dev",
	"build",
	"run",
	"task",
	"check",
	"test",
	"ci",
	"doctor",
	"hooks",
	"add",
	"install",
	"update",
	"remove",
	"metadata",
	"schema",
	"completions",
	"help",
}

type FlagDoc = {
	flag: string,
	text: string,
}

const FLAGS: { FlagDoc } = {
	{ flag = "--version", text = "print the version" },
	{ flag = "--help", text = "print this help" },
	{ flag = "--no-color", text = "disable ANSI colors (or set NO_COLOR)" },
	{ flag = "--force", text = "for init: overwrite sherpa.toml" },
	{ flag = "--yes", text = "for init: no prompts, use defaults" },
	{ flag = "--preset=<name>", text = "for init: roblox-game, roblox-plugin, roblox-package, lune-app, ..." },
	{ flag = "--name=<name>", text = "for init: project name" },
	{ flag = "--runtime=<runtime>", text = "for init: roblox, lune or lute" },
	{ flag = "--target=<target>", text = "for init: runtime-specific target" },
	{ flag = "--test=<runner>", text = "for init: lute, lune, rocale (roblox only) or none" },
	{ flag = "--editor=<editor>", text = "for init: vscode or none" },
	{ flag = "--no-install", text = "for init: skip 'rokit install'" },
	{ flag = "--profile=<name>", text = "for build/dev: dev, prod or a [build.profiles.<name>]" },
	{ flag = "--fix", text = "for doctor: install the toolchain and re-sync first" },
	{ flag = "--force-rojo", text = "for sync: regenerate default.project.json" },
	{ flag = "--format-version=1", text = "for metadata: output contract version (default 1)" },
}

const function pad(text: string, width: number): string
	return text .. string.rep(" ", math.max(width - #text, 0))
end

const function renderCommands(): { string }
	const lines = { "Commands:" }
	local width = 0
	for _, command in COMMANDS do
		width = math.max(width, #command.usage)
	end

	for _, name in COMMAND_ORDER do
		const command = COMMANDS[name]
		table.insert(lines, `  {pad(command.usage, width)}  {command.summary}`)
	end

	return lines
end

const function renderFlags(): { string }
	const lines = { "Flags:" }
	local width = 0
	for _, flag in FLAGS do
		width = math.max(width, #flag.flag)
	end

	for _, flag in FLAGS do
		table.insert(lines, `  {pad(flag.flag, width)}  {flag.text}`)
	end

	return lines
end

const function renderHelp(): string
	const lines = {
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

	const plugins = external.discover(externalDirs())
	if #plugins > 0 then
		table.insert(lines, "")
		table.insert(lines, "External commands:")
		local width = 0
		for _, plugin in plugins do
			width = math.max(width, #plugin.name)
		end
		for _, plugin in plugins do
			table.insert(lines, `  {pad(plugin.name, width)}  {plugin.path}`)
		end
	end

	table.insert(lines, "")
	table.insert(lines, "Run 'sherpa help <command>' for details on a single command.")

	return table.concat(lines, "\n")
end

const function renderTopic(name: string): string
	const command = COMMANDS[name]
	const lines = {
		`sherpa {command.usage}`,
		"",
		command.details or command.summary,
	}

	return table.concat(lines, "\n")
end

--- Built-in commands plus discovered plugins, for typo suggestions.
const function commandCandidates(): { string }
	const candidates: { string } = {}
	for _, name in COMMAND_ORDER do
		table.insert(candidates, name)
	end
	for _, plugin in external.discover(externalDirs()) do
		table.insert(candidates, plugin.name)
	end
	return candidates
end

const function reportUnknownCommand(command: string)
	const suggestion = suggest.closest(command, commandCandidates())
	ui.error(`unknown command "{command}"`)
	if suggestion then
		ui.newline()
		print(`  Did you mean '{suggestion}'?`)
		ui.newline()
		print("Run 'sherpa help' for a list of available commands.")
	else
		print("Run 'sherpa help' to list commands.")
	end
end

--- Print the general help, or help for a single command. Returns the exit code.
function Main.help(topic: string?): number
	if topic == nil or topic == "" then
		print(renderHelp())
		return 0
	end

	if COMMANDS[topic] == nil then
		ui.error(`help: unknown command "{topic}"`)
		const suggestion = suggest.closest(topic, commandCandidates())
		if suggestion then
			ui.newline()
			print(`  Did you mean '{suggestion}'?`)
		end
		print("Run 'sherpa help' to list commands.")
		return 2
	end

	print(renderTopic(topic))
	return 0
end

const function runHooks(parsed: args.ParsedArgs): number
	const action = parsed.positionals[1] or "install"
	const project = context.discover()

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
---
--- Returns `nil` for a command sherpa does not know, so the caller can look for a
--- `sherpa-<name>` plugin before reporting an error.
function Main.dispatch(parsed: args.ParsedArgs, rawArgv: { string }?): number?
	const command = parsed.command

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
		const project = context.discover()
		dev.run(project, Main.profile(parsed, project.config, "dev"))
		return 0
	end

	if command == "build" then
		const project = context.discover()
		return build.run(project, Main.profile(parsed, project.config, "prod"))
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

	if command == "task" then
		return task.run(context.discover(), parsed.positionals[1], parsed.passthrough)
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

	if
		command == "add"
		or command == "install"
		or command == "update"
		or command == "remove"
		or command == "upgrade"
	then
		if command == "upgrade" then
			ui.warn("'sherpa upgrade' is deprecated; use 'sherpa update'")
		end
		const raw = commandArguments(rawArgv, command)
		const forwarded = if #raw > 0 then raw else parsed.positionals
		return pkg.run(context.discover(), command, forwarded)
	end

	if command == "metadata" then
		return metadataCommand.run(parsed)
	end

	if command == "schema" then
		return schemaCommand.run()
	end

	if command == "completions" then
		return completionsCommand.run(parsed)
	end

	-- Not built in: the caller tries `sherpa-<command>` before reporting an error.
	return nil
end

--- Resolve `--profile=<name>` (with `--dev` as the legacy alias for `--profile=dev`).
function Main.profile(parsed: args.ParsedArgs, projectConfig: types.SherpaConfig, fallback: string): string
	local name = args.value(parsed, "profile")
	if name == nil and args.isTrue(parsed, "dev") then
		name = "dev"
	end
	if name == nil then
		return fallback
	end

	if not config.hasProfile(projectConfig, name :: string) then
		errors.usage(
			`unknown build profile "{name}" (available: {table.concat(config.profileNames(projectConfig), ", ")})`
		)
	end

	return name :: string
end

--- Run `sherpa-<name>` when the command is not built in. Returns `nil` when no plugin exists.
const function runExternal(command: string, raw: { string }): number?
	const plugin = external.locate(command, externalDirs())
	if plugin == nil then
		return nil
	end

	const argv: { string } = { plugin }
	const index = commandIndex(raw, command)
	if index then
		for position = index + 1, #raw do
			table.insert(argv, raw[position])
		end
	end

	ui.info(`external command: {plugin}`)

	-- A valid project provides the same normalized data as `sherpa metadata`. Broken or missing
	-- projects do not prevent the external command from running; it just receives no project env.
	local env: { [string]: string }? = nil
	const root = context.findRoot()
	if root ~= nil then
		const ok, project = pcall(context.create, root)
		if ok then
			env = metadata.environment(project :: types.ProjectContext, command, process.execPath())
		end
	end

	const code = runner.runInherit(argv, { cwd = process.cwd(), env = env })
	return code
end

--- Entry point: returns the exit code, never throws.
---
--- `argv` holds the arguments without the executable name.
function Main.run(argv: { string }): number
	const parsed = args.parse(argv)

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
		const topic = if parsed.command ~= "help" then parsed.command else parsed.positionals[1]
		return Main.help(topic)
	end

	const ok, result = xpcall(function()
		return Main.dispatch(parsed, argv)
	end, function(err)
		return err
	end)

	if not ok then
		const message, code = errors.describe(result)
		ui.error(message)
		return code
	end

	if result == nil then
		-- An unknown command: hand it to `sherpa-<name>` before giving up.
		const externalCode = runExternal(parsed.command :: string, argv)
		if externalCode ~= nil then
			return externalCode :: number
		end

		reportUnknownCommand(parsed.command :: string)
		return 2
	end

	return result or 0
end

process.exit(Main.run((function()
	const argv = table.clone(process.args)
	-- Lute puts the script/binary path first.
	table.remove(argv, 1)
	return argv
end)()))
