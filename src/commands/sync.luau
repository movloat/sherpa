-- `sherpa sync`: generate configs, types, and editor settings.

const net = require("@std/net")
const path = require("@std/path")

const configModule = require("@core/config")
const context = require("@core/context")
const darkluaGenerator = require("@generators/darklua")
const darkluaTool = require("@tools/darklua")
const editors = require("@editors/editors")
const fsExtra = require("@utils/fs_extra")
const gitignoreGenerator = require("@generators/gitignore")
const luaurcGenerator = require("@generators/luaurc")
const rojoGenerator = require("@generators/rojo")
const pesdeGenerator = require("@generators/pesde")
const rokitGenerator = require("@generators/rokit")
const schemaGenerator = require("@core/schema")
const state = require("@core/state")
const styluaGenerator = require("@generators/stylua")
const typedefs = require("@core/typedefs")
const types = require("@src/types")
const ui = require("@utils/ui")

const Sync = {}

export type Options = {
	silent: boolean?,
	forceRojo: boolean?,
}

export type Summary = {
	changed: { string },
	unchanged: { string },
	skipped: { string },
}

const GLOBAL_TYPES_URL = "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau"

const function writeTracked(ctx: types.ProjectContext, relative: string, content: string, summary: Summary): boolean
	const target = context.pathOf(ctx, relative)
	const changed = fsExtra.writeIfChanged(target, content)

	if changed then
		table.insert(summary.changed, relative)
	else
		table.insert(summary.unchanged, relative)
	end

	return changed
end

const function ensureGlobalTypes(ctx: types.ProjectContext, summary: Summary)
	if ctx.config.project.runtime ~= "roblox" then
		return
	end

	if fsExtra.isFile(ctx.globalTypesPath) then
		return
	end

	const ok, response = pcall(function()
		return net.request(GLOBAL_TYPES_URL, { timeout = 10 })
	end)

	if ok and response.ok and response.body ~= "" then
		fsExtra.writeFile(ctx.globalTypesPath, response.body)
		table.insert(summary.changed, ".sherpa/globalTypes.d.luau")
	else
		table.insert(summary.skipped, ".sherpa/globalTypes.d.luau")
		ui.warn("could not download globalTypes.d.luau - Roblox types in the IDE will be incomplete")
	end
end

--- Generate all configs and update state.
function Sync.run(ctx: types.ProjectContext, options: Options?): Summary
	const opts: Options = options or {}
	const summary: Summary = { changed = {}, unchanged = {}, skipped = {} }

	fsExtra.ensureDir(ctx.sherpaDir)

	const runtimeAliases = typedefs.aliases(ctx, opts.silent)

	writeTracked(ctx, ".luaurc", luaurcGenerator.generate(ctx, runtimeAliases), summary)
	writeTracked(ctx, "stylua.toml", styluaGenerator.generate(ctx), summary)
	writeTracked(ctx, ".sherpa/sherpa.schema.json", schemaGenerator.generate(), summary)

	for _, profileName in configModule.profileNames(ctx.config) do
		const profile = configModule.buildProfile(ctx.config, profileName) :: types.BuildProfileConfig
		writeTracked(ctx, darkluaTool.configPath(profileName), darkluaGenerator.generate(ctx, profile), summary)
	end

	if ctx.config.project.runtime == "roblox" then
		const defaultProjectPath = context.pathOf(ctx, "default.project.json")
		local existing = fsExtra.readFile(defaultProjectPath)

		if existing == nil or opts.forceRojo then
			const generated = rojoGenerator.generateProject(ctx)
			if fsExtra.writeIfChanged(defaultProjectPath, generated) then
				table.insert(summary.changed, "default.project.json")
			else
				table.insert(summary.unchanged, "default.project.json")
			end
			existing = generated
		else
			table.insert(summary.unchanged, "default.project.json")
		end

		-- Link package directories that appeared after the file was written, before the
		-- build/dev variants are derived from it.
		for relative in rojoGenerator.linkTargets do
			if fsExtra.isDir(context.pathOf(ctx, relative)) then
				const linked = rojoGenerator.linkPath(existing :: string, relative)
				if linked ~= nil and linked ~= existing then
					fsExtra.writeFile(defaultProjectPath, linked :: string)
					existing = linked
					table.insert(summary.changed, "default.project.json")
					if not opts.silent then
						ui.info(`linked {relative}/ into default.project.json`)
					end
				end
			end
		end

		const buildProject = rojoGenerator.generateBuildProject(ctx, existing :: string)
		writeTracked(ctx, ".sherpa/build.project.json", buildProject, summary)

		const devProject = rojoGenerator.generateBuildProject(ctx, existing :: string, "dist-dev")
		writeTracked(ctx, ".sherpa/dev.project.json", devProject, summary)
	end

	const gitignoreText = fsExtra.readFile(context.pathOf(ctx, ".gitignore"))
	writeTracked(ctx, ".gitignore", gitignoreGenerator.generate(gitignoreText), summary)

	const rokitPath = context.pathOf(ctx, rokitGenerator.fileName)
	writeTracked(ctx, rokitGenerator.fileName, rokitGenerator.update(fsExtra.readFile(rokitPath), ctx.config), summary)

	const pesdePath = context.pathOf(ctx, "pesde.toml")
	const pesdeText = fsExtra.readFile(pesdePath)

	if pesdeText == nil then
		writeTracked(ctx, "pesde.toml", pesdeGenerator.generate(ctx.config), summary)
	else
		const withPackages = pesdeGenerator.applyPackages(pesdeText, ctx.config)
		const repaired, fixes = pesdeGenerator.repair(withPackages, ctx.config)
		if repaired ~= pesdeText then
			fsExtra.writeFile(pesdePath, repaired)
			table.insert(summary.changed, "pesde.toml")
			if #fixes > 0 and not opts.silent then
				ui.warn(`pesde.toml needed a fix for pesde ({table.concat(fixes, ", ")}); updated it`)
			end
		end
	end

	ensureGlobalTypes(ctx, summary)

	for _, relative in editors.sync(ctx) do
		table.insert(summary.changed, relative)
	end

	state.markSynced(ctx)

	if not opts.silent then
		if #summary.changed == 0 then
			ui.info("configs are up to date, no files changed")
		else
			ui.ok(`updated: {table.concat(summary.changed, ", ")}`)
		end
	end

	return summary
end

--- Whether the project is initialized (`sync` has run at least once).
function Sync.isInitialized(ctx: types.ProjectContext): boolean
	return fsExtra.isDir(ctx.sherpaDir) and fsExtra.isFile(path.format(path.join(ctx.sherpaDir, "state.json")))
end

return table.freeze(Sync)
