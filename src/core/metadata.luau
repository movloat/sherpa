-- Normalized project metadata for `sherpa metadata` and external subcommands.
--
-- The data contract is language-agnostic: every path is absolute, every profile is already
-- resolved, and the JSON representation uses sorted keys.

const path = require("@std/path")

const context = require("@core/context")
const jsonx = require("@utils/jsonx")
const state = require("@core/state")
const toolchain = require("@src/toolchain")
const types = require("@src/types")

const Metadata = {}

export type Paths = {
	root: string,
	manifest: string,
	sherpa_dir: string,
	src_dir: string,
	entry: string,
	dist: string,
	dist_dev: string,
	sourcemap: string,
	build_project: string,
	dev_project: string,
	global_types: string,
	state: string,
	package_dirs: { [string]: string },
}

export type Document = {
	format_version: number,
	project: types.ProjectConfig,
	aliases: { [string]: string },
	editor: types.EditorConfig,
	build: types.BuildConfig,
	tasks: types.TasksConfig,
	hooks: types.HooksConfig,
	test: types.TestConfig?,
	check: types.CheckConfig,
	tools: types.ToolOverrides,
	tool_pins: types.ToolPins,
	packages: types.PackagesConfig?,
	plugins: types.PluginsConfig,
	paths: Paths,
}

const PACKAGE_DIRS: { string } = { "roblox_packages", "roblox_server_packages", "luau_packages" }

const function absolute(value: string): string
	return path.format(path.resolve(value))
end

--- Build the metadata document for a project context.
function Metadata.build(ctx: types.ProjectContext): Document
	const packages: { [string]: string } = {}
	for _, directory in PACKAGE_DIRS do
		packages[directory] = absolute(context.pathOf(ctx, directory))
	end

	return {
		format_version = 1,
		project = ctx.config.project,
		aliases = ctx.config.aliases,
		editor = ctx.config.editor,
		build = ctx.config.build,
		tasks = ctx.config.tasks,
		hooks = ctx.config.hooks,
		test = ctx.config.test,
		check = ctx.config.check,
		tools = ctx.config.tools,
		tool_pins = toolchain.pinsFor(ctx.config),
		packages = ctx.config.packages,
		plugins = ctx.config.plugins,
		paths = {
			root = absolute(ctx.root),
			manifest = absolute(ctx.configPath),
			sherpa_dir = absolute(ctx.sherpaDir),
			src_dir = absolute(context.srcPath(ctx)),
			entry = absolute(context.entryPath(ctx)),
			dist = absolute(ctx.distDir),
			dist_dev = absolute(ctx.distDevDir),
			sourcemap = absolute(ctx.sourcemapPath),
			build_project = absolute(ctx.buildProjectPath),
			dev_project = absolute(ctx.devProjectPath),
			global_types = absolute(ctx.globalTypesPath),
			state = absolute(ctx.statePath),
			package_dirs = packages,
		},
	}
end

--- Deterministic JSON for the metadata document.
function Metadata.json(ctx: types.ProjectContext): string
	return jsonx.encodePretty(Metadata.build(ctx)) .. "\n"
end

--- Environment variables injected into `sherpa-<name>` external subcommands.
function Metadata.environment(ctx: types.ProjectContext, pluginName: string, bin: string): { [string]: string }
	const pluginConfig = ctx.config.plugins[pluginName] or {}
	const env: { [string]: string } = {
		SHERPA_MANIFEST_PATH = absolute(ctx.configPath),
		SHERPA_PROJECT_ROOT = absolute(ctx.root),
		SHERPA_PROJECT_NAME = ctx.config.project.name,
		SHERPA_RUNTIME = ctx.config.project.runtime,
		SHERPA_TARGET = ctx.config.project.target,
		SHERPA_SRC_DIR = absolute(context.srcPath(ctx)),
		SHERPA_ENTRY = absolute(context.entryPath(ctx)),
		SHERPA_CACHE_DIR = absolute(ctx.sherpaDir),
		SHERPA_BIN = absolute(bin),
		SHERPA_SYNC_NEEDED = if state.needsSync(ctx) then "1" else "0",
		SHERPA_PLUGIN_CONFIG = jsonx.encode(pluginConfig),
	}

	if ctx.config.project.runtime == "roblox" then
		env.SHERPA_SOURCEMAP_PATH = absolute(ctx.sourcemapPath)
	end

	return env
end

return table.freeze(Metadata)
