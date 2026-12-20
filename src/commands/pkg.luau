-- `sherpa add|install|update|remove [pkg|tool] ...`: manage pesde packages or rokit tools.

const context = require("@core/context")
const errors = require("@utils/errors")
const fsExtra = require("@utils/fs_extra")
const manifest = require("@core/manifest")
const pesde = require("@tools/pesde")
const pesdeGenerator = require("@generators/pesde")
const rokit = require("@tools/rokit")
const rokitGenerator = require("@generators/rokit")
const rojo = require("@tools/rojo")
const rojoGenerator = require("@generators/rojo")
const sync = require("@commands/sync")
const toolchain = require("@src/toolchain")
const types = require("@src/types")
const ui = require("@utils/ui")

const Pkg = {}

export type Kind = "pkg" | "tool"

--- Split the optional leading `pkg|tool` selector; a missing selector defaults to `pkg`.
function Pkg.parseKind(args: { string }): (Kind, { string })
	const head = args[1]
	if head == "pkg" or head == "tool" then
		const rest: { string } = {}
		for index = 2, #args do
			table.insert(rest, args[index])
		end
		return head :: Kind, rest
	end

	const copy: { string } = {}
	for _, item in args do
		table.insert(copy, item)
	end
	return "pkg", copy
end

const function linkPackages(ctx: types.ProjectContext)
	const projectPath = context.pathOf(ctx, "default.project.json")
	const projectText = fsExtra.readFile(projectPath)
	if projectText == nil then
		return
	end

	local current = projectText :: string
	for relative in rojoGenerator.linkTargets do
		if fsExtra.isDir(context.pathOf(ctx, relative)) then
			const linked = rojoGenerator.linkPath(current, relative)
			if linked ~= nil and linked ~= current then
				current = linked
				ui.ok(`linked {relative}/ into default.project.json`)
			end
		end
	end
	fsExtra.writeFile(projectPath, current)
end

const function mirrorPackages(ctx: types.ProjectContext): types.ProjectContext
	const pesdePath = context.pathOf(ctx, "pesde.toml")
	const pesdeText = fsExtra.readFile(pesdePath)
	if pesdeText == nil then
		return ctx
	end

	const packages = pesdeGenerator.readPackages(pesdeText :: string)
	const configText = fsExtra.readFile(ctx.configPath)
	if configText == nil then
		return ctx
	end

	const updated = manifest.writePackages(configText :: string, packages)
	if updated == configText then
		return ctx
	end

	fsExtra.writeFile(ctx.configPath, updated)
	return context.create(ctx.root)
end

const function finishPkg(ctx: types.ProjectContext)
	sync.run(ctx, { silent = true })

	if ctx.config.project.runtime == "roblox" then
		linkPackages(ctx)
		const ok = pcall(rojo.sourcemap, ctx)
		if not ok then
			ui.warn("could not update sourcemap.json")
		end
	end
end

const function runPkg(ctx: types.ProjectContext, subcommand: string, args: { string }): number
	if not pesde.available() then
		errors.tool("pesde", "not found in PATH")
	end

	const pesdeCommand = if subcommand == "upgrade" then "update" else subcommand
	if
		pesdeCommand ~= "add"
		and pesdeCommand ~= "install"
		and pesdeCommand ~= "update"
		and pesdeCommand ~= "remove"
	then
		errors.usage(`pkg: unsupported subcommand "{subcommand}"`)
	end

	sync.run(ctx, { silent = true })

	const argv: { string } = { pesdeCommand }
	for _, item in args do
		table.insert(argv, item)
	end

	const code = pesde.runInherit(argv, ctx.root)
	if code ~= 0 then
		return code
	end

	local current = ctx
	if pesdeCommand == "add" or pesdeCommand == "remove" then
		current = mirrorPackages(current)
	end
	finishPkg(current)

	ui.ok(`pesde {pesdeCommand} finished`)
	return 0
end

const function currentPins(ctx: types.ProjectContext): types.ToolPins
	const pins: types.ToolPins = {}
	if ctx.config.toolPins ~= nil then
		for name, pin in ctx.config.toolPins :: types.ToolPins do
			pins[name] = pin
		end
		return pins
	end
	for name, pin in toolchain.pinsFor(ctx.config) do
		pins[name] = pin
	end
	return pins
end

const function writeTools(ctx: types.ProjectContext, pins: types.ToolPins): types.ProjectContext
	const configText = fsExtra.readFile(ctx.configPath)
	if configText == nil then
		errors.config("sherpa.toml not found")
	end
	fsExtra.writeFile(ctx.configPath, manifest.writeTools(configText :: string, pins))
	return context.create(ctx.root)
end

const function syncToolsFromRokit(ctx: types.ProjectContext): types.ProjectContext?
	const rokitText = fsExtra.readFile(context.pathOf(ctx, "rokit.toml"))
	if rokitText == nil then
		return nil
	end
	const reloaded = writeTools(ctx, rokitGenerator.readPins(rokitText :: string))
	sync.run(reloaded, { silent = true })
	return reloaded
end

const function runTool(ctx: types.ProjectContext, subcommand: string, args: { string }): number
	if subcommand == "remove" then
		const name = args[1]
		if name == nil or name == "" then
			errors.usage("remove tool: missing tool name")
		end

		const pins = currentPins(ctx)
		if pins[name :: string] == nil then
			errors.usage(`remove tool: "{name}" is not pinned`)
		end
		pins[name :: string] = nil

		const reloaded = writeTools(ctx, pins)
		sync.run(reloaded, { silent = true })
		ui.ok(`removed tool {name}`)
		return 0
	end

	if subcommand == "add" or subcommand == "install" or subcommand == "update" then
		if not rokit.available() then
			errors.tool("rokit", "not found in PATH")
		end
		sync.run(ctx, { silent = true })

		const argv: { string } = if subcommand == "install" then { "install", "--no-trust-check" } else { subcommand }
		for _, item in args do
			table.insert(argv, item)
		end

		const code = rokit.runInherit(argv, ctx.root)
		if code ~= 0 then
			return code
		end

		if subcommand == "add" or subcommand == "update" then
			syncToolsFromRokit(ctx)
		end

		ui.ok(`rokit {subcommand} finished`)
		return 0
	end

	errors.usage(`tool: unsupported subcommand "{subcommand}"`)
	return 2
end

--- Run one package/tool management command.
function Pkg.run(ctx: types.ProjectContext, subcommand: string, rawArgs: { string }): number
	const normalized = if subcommand == "upgrade" then "update" else subcommand
	const kind, args = Pkg.parseKind(rawArgs)
	if kind == "tool" then
		return runTool(ctx, normalized, args)
	end
	return runPkg(ctx, normalized, args)
end

return table.freeze(Pkg)
