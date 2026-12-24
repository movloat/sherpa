-- `sherpa init`: project creation wizard.

const path = require("@std/path")
const process = require("@lute/process")

const completionsInstall = require("@core/completions_install")
const context = require("@core/context")
const errors = require("@utils/errors")
const fsExtra = require("@utils/fs_extra")
const git = require("@tools/git")
const manifest = require("@core/manifest")
const presets = require("@core/presets")
const runner = require("@tools/runner")
const rokitGenerator = require("@generators/rokit")
const sync = require("@commands/sync")
const templates = require("@templates/templates")
const tomlWriter = require("@utils/toml_writer")
const types = require("@src/types")
const ui = require("@utils/ui")

const Init = {}

export type Options = {
	force: boolean?,
	directory: string?,
	name: string?,
	runtime: string?,
	target: string?,
	editor: string?,
	preset: string?,
	test: string?,
	yes: boolean?,
	noInstall: boolean?,
}

const RUNTIME_LABELS: { string } = {
	"roblox - game/plugin/package",
	"lune - CLI/scripts on Lune",
	"lute - utilities on Lute",
}

const RUNTIMES: { types.Runtime } = { "roblox", "lune", "lute" }

--- Test runner choices; `none` means "no [test] section". Open Cloud execution is Roblox-only.
const function testChoicesFor(runtime: types.Runtime): { string }
	if runtime == "roblox" then
		return { "rocale", "lute", "lune", "none" }
	end
	return { "lute", "lune", "none" }
end

--- Runner picked for `--yes` when the user did not choose one.
const DEFAULT_RUNNER: { [string]: string } = {
	roblox = "rocale",
	lune = "lune",
	lute = "lute",
}

const function targetsFor(runtime: types.Runtime): { types.Target }
	if runtime == "roblox" then
		return { "game", "plugin", "package" }
	end
	return { "general", "package" }
end

const function targetLabels(runtime: types.Runtime): { string }
	const labels: { string } = {}
	for _, target in targetsFor(runtime) do
		table.insert(labels, target)
	end
	return labels
end

const function configTable(
	name: string,
	runtime: types.Runtime,
	target: types.Target,
	editorType: string,
	testRunner: string?
): { [string]: types.TomlValue }
	const aliases: { [string]: types.TomlValue } = {}
	if runtime == "roblox" then
		aliases.shared = "src/shared"
		if target == "game" then
			aliases.server = "src/server"
			aliases.client = "src/client"
		end
	end

	const config: { [string]: unknown } = {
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
			extensions = true,
			tasks = true,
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
			lute = true,
		},
	}

	if testRunner then
		config.test = { runner = testRunner, entrypoint = "tests/run.luau" }
	end

	return config :: { [string]: types.TomlValue }
end

const function defaultName(root: string): string
	const base = path.basename(root)
	if base == nil or base == "" or base == "." then
		return "my-project"
	end
	return base
end

const function scaffold(ctx: types.ProjectContext, runtime: types.Runtime, target: types.Target): { string }
	const written: { string } = {}
	const files = templates.get(runtime, target)

	for relative, content in files do
		fsExtra.writeFile(context.pathOf(ctx, relative), content)
		table.insert(written, relative)
	end

	table.sort(written)
	return written
end

--- Starter test the configured runner can execute right away.
const STARTER_TEST = [[
-- Starter test: `sherpa test` runs this file with the runner from sherpa.toml.

local checks = 0

local function expect(condition: boolean, message: string)
	if not condition then
		error(`check failed: {message}`, 0)
	end
	checks += 1
end

expect(1 + 1 == 2, "math still works")
expect(#("sherpa") == 6, "string length survives")

print(`ok - {checks} checks passed`)
]]

--- Commented skeleton for `[tool_options.rocale]`, added only when rocale is the chosen runner.
const ROCALE_HINT = [[

# Open Cloud settings for `sherpa test` (runner = "rocale").
# Fill in the IDs from the Creator Dashboard and set ROBLOX_API_KEY in the environment.
[tool_options.rocale]
# universe_id = 1234567890
# place_id = 9876543210
# load_project = "default.project.json"
]]

const function scaffoldTest(ctx: types.ProjectContext): string
	fsExtra.writeFile(context.pathOf(ctx, "tests/run.luau"), STARTER_TEST)
	return "tests/run.luau"
end

const function initGit(ctx: types.ProjectContext)
	if not git.available() then
		ui.warn("git not found in PATH - repository initialization skipped")
		return
	end

	if git.isRepo(ctx.root) then
		-- Never commit into an existing repository: it may be a parent repository that contains
		-- unrelated work, and `git add -A` would stage that work too.
		ui.info("git repository already exists; skipping the initial commit")
		return
	end

	git.init(ctx.root)

	if not git.identityConfigured(ctx.root) then
		ui.warn("git identity is not set; skipping the first commit")
		return
	end

	git.addAll(ctx.root)
	git.commit(ctx.root, "chore: init project with sherpa")
end

--- Install the pinned toolchain.
---
--- `rokit` asks for trust the first time it installs a tool; sherpa pins exact versions from the
--- official registry, so the prompt is skipped and the decision is printed instead. Without that,
--- "install everything for me" would mean answering a prompt per tool.
const function installToolchain(ctx: types.ProjectContext): boolean
	if runner.which("rokit") == nil then
		ui.warn("rokit not found in PATH - run 'rokit install' yourself after installing rokit")
		return false
	end

	ui.info("installing pinned tools (rokit install --no-trust-check)")

	const code = runner.runInherit({ "rokit", "install", "--no-trust-check" }, { cwd = ctx.root })
	if code ~= 0 then
		ui.warn(`rokit install exited with code {code}; run 'rokit install' manually to finish the setup`)
		return false
	end

	return true
end

--- Resolve the latest tool versions with one `rokit update`, then record them in `[tools]`.
const function resolveToolchain(ctx: types.ProjectContext): types.ProjectContext
	ui.info("resolving latest tool versions (rokit update)")

	const code = runner.runInherit({ "rokit", "update" }, { cwd = ctx.root })
	if code ~= 0 then
		ui.warn(`rokit update exited with code {code}; keeping baseline tool versions`)
		return ctx
	end

	const rokitText = fsExtra.readFile(context.pathOf(ctx, "rokit.toml"))
	if rokitText == nil then
		return ctx
	end
	const pins = rokitGenerator.readPins(rokitText :: string)
	if next(pins) == nil then
		return ctx
	end

	const configText = fsExtra.readFile(ctx.configPath)
	if configText == nil then
		return ctx
	end
	fsExtra.writeFile(ctx.configPath, manifest.writeTools(configText :: string, pins))
	return context.create(ctx.root)
end

const function runtimeFrom(value: string?): types.Runtime?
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

const function targetFrom(runtime: types.Runtime, value: string?): types.Target?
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

type Choice = {
	runtime: types.Runtime,
	target: types.Target,
	testRunner: string?,
}

--- Resolve runtime/target/test runner from flags, the preset, or the wizard prompts.
const function choose(opts: Options): Choice
	const explicitRuntime = runtimeFrom(opts.runtime)
	if opts.runtime ~= nil and explicitRuntime == nil then
		errors.usage(`init: unknown runtime "{opts.runtime}"`)
	end

	const preset = if opts.preset then presets.get(opts.preset :: string) else nil
	if opts.preset ~= nil and preset == nil then
		errors.usage(`init: unknown preset "{opts.preset}" (available: {table.concat(presets.names(), ", ")})`)
	end

	local runtime = explicitRuntime
	local target: types.Target? = nil
	local testRunner: string? = nil

	if preset then
		if explicitRuntime ~= nil and explicitRuntime ~= preset.runtime then
			errors.usage(`init: preset "{preset.name}" is for runtime "{preset.runtime}", not "{explicitRuntime}"`)
		end
		runtime = preset.runtime
		target = targetFrom(runtime :: types.Runtime, opts.target) or preset.target
		testRunner = preset.testRunner
	elseif runtime then
		target = targetFrom(runtime :: types.Runtime, opts.target)
		if opts.target ~= nil and target == nil then
			errors.usage(`init: target "{opts.target}" is not available for runtime "{runtime}"`)
		end
	elseif not opts.yes then
		const labels = presets.labels()
		table.insert(labels, "custom - choose runtime and target yourself")
		const index = ui.select("Preset", labels, 1)
		const chosen = presets.list[index]

		if chosen then
			runtime = chosen.runtime
			target = chosen.target
			testRunner = chosen.testRunner
		end
	end

	if runtime == nil then
		runtime = if opts.yes then "roblox" else RUNTIMES[ui.select("Runtime", RUNTIME_LABELS, 1)]
	end
	const selectedRuntime = runtime :: types.Runtime

	if target == nil then
		target = if opts.yes
			then targetsFor(selectedRuntime)[1]
			else targetsFor(selectedRuntime)[ui.select("Target", targetLabels(selectedRuntime), 1)]
	end
	const selectedTarget = target :: types.Target

	if opts.test ~= nil then
		const testChoices = testChoicesFor(selectedRuntime)
		if opts.test == "none" then
			testRunner = nil
		elseif table.find(testChoices, opts.test :: string) then
			testRunner = opts.test
		else
			errors.usage(`init: unknown test runner "{opts.test}" (available: {table.concat(testChoices, ", ")})`)
		end
	elseif not opts.yes and not preset then
		const testChoices = testChoicesFor(selectedRuntime)
		const defaultIndex = table.find(testChoices, DEFAULT_RUNNER[selectedRuntime]) or 1
		const index = ui.select("Test runner", testChoices, defaultIndex)
		testRunner = if testChoices[index] == "none" then nil else testChoices[index]
	end

	if testRunner == "rocale" and selectedRuntime ~= "roblox" then
		errors.usage("init: the rocale test runner is only available for the roblox runtime")
	end

	return { runtime = selectedRuntime, target = selectedTarget, testRunner = testRunner }
end

--- Run the wizard.
function Init.run(options: Options?)
	const opts: Options = options or {}
	const directory = if opts.directory then opts.directory else process.cwd()
	const root = path.format(path.resolve(directory))

	fsExtra.ensureDir(root)

	const configPath = path.format(path.join(root, context.configFileName))
	if fsExtra.isFile(configPath) and not opts.force and not opts.yes then
		if not ui.confirm("sherpa.toml already exists. Overwrite?", false) then
			ui.info("cancelled")
			return
		end
	end

	ui.header("Creating a sherpa project")

	local name = opts.name
	if name == nil or name == "" then
		if opts.yes then
			name = defaultName(root)
		else
			const answer = ui.question(`Project name [{defaultName(root)}]: `)
			name = if answer == "" then defaultName(root) else answer
		end
	end

	const choice = choose(opts)

	local editorType = opts.editor
	if editorType == nil then
		const suggestsVscode = runner.which("code") ~= nil or fsExtra.isDir(path.format(path.join(root, ".vscode")))
		if opts.yes then
			editorType = if suggestsVscode then "vscode" else "none"
		else
			editorType = if ui.select("Editor", { "vscode", "none" }, if suggestsVscode then 1 else 2) == 1
				then "vscode"
				else "none"
		end
	end

	local completionShell: string? = nil
	local installCompletions = false
	if not opts.yes then
		completionShell = completionsInstall.detect()
		if completionShell then
			const label = completionsInstall.label(completionShell :: string)
			installCompletions = ui.confirm(`Install shell completions for {label} now?`, true)
		else
			ui.info(
				"shell completions: could not detect the current shell; use 'sherpa completions <bash|zsh|fish|powershell>'"
			)
		end
	end

	const generated =
		configTable(name :: string, choice.runtime, choice.target, editorType :: string, choice.testRunner)
	const configText = "#:schema ./.sherpa/sherpa.schema.json\n"
		.. tomlWriter.encode(generated)
		.. if choice.testRunner == "rocale" then ROCALE_HINT else ""
	fsExtra.writeFile(configPath, configText)

	local ctx = context.create(root)
	const written = scaffold(ctx, choice.runtime, choice.target)

	if choice.testRunner then
		table.insert(written, scaffoldTest(ctx))
	end

	-- `rokit install` needs the manifest, so write it before syncing the rest.
	const rokitPath = context.pathOf(ctx, rokitGenerator.fileName)
	if not fsExtra.isFile(rokitPath) then
		fsExtra.writeFile(rokitPath, rokitGenerator.generate(ctx.config))
		table.insert(written, rokitGenerator.fileName)
	end

	ui.ok(`created files: {table.concat(written, ", ")}`)

	if not opts.noInstall then
		if runner.which("rokit") == nil then
			ui.warn("rokit not found in PATH - run 'rokit install' yourself after installing rokit")
		else
			ctx = resolveToolchain(ctx)
			installToolchain(ctx)
		end
	end

	sync.run(ctx, { silent = false })

	if installCompletions and completionShell then
		const shell = completionShell :: string
		const ok, resultOrError = pcall(function()
			return completionsInstall.install(shell)
		end)
		if ok then
			const result = resultOrError :: {
				scriptPath: string,
				profilePath: string?,
			}
			ui.ok(`installed {completionsInstall.label(shell)} completions: {result.scriptPath}`)
			if result.profilePath then
				ui.info(`added the completion loader to {result.profilePath}; restart your shell to activate it`)
			else
				ui.info("restart your shell to activate completions")
			end
		else
			ui.warn(`could not install shell completions: {tostring(resultOrError)}`)
		end
	end

	initGit(ctx)

	if editorType == "vscode" then
		ui.info(
			"VS Code hides .vscode and .sherpa in the Explorer; rokit.toml, .gitignore and sourcemap.json are nested under sherpa.toml"
		)
	end

	ui.newline()
	ui.ok(
		`project "{name}" is ready (runtime: {choice.runtime}, target: {choice.target}, tests: {choice.testRunner or "off"})`
	)
end

return table.freeze(Init)
