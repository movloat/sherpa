-- Project root discovery and context path resolution.

const fs = require("@std/fs")
const path = require("@std/path")
const platform = require("@std/system/platform")

const config = require("@core/config")
const errors = require("@utils/errors")
const types = require("@src/types")

const Context = {}

--- Project config file name.
Context.configFileName = "sherpa.toml"

--- Walk up from `startDir` looking for `sherpa.toml`.
function Context.findRoot(startDir: string?): string?
	local current = startDir or path.format(path.resolve("."))

	while true do
		const candidate = path.format(path.join(current, Context.configFileName))
		if fs.exists(candidate) then
			return current
		end

		const parent = path.dirname(current)
		if parent == current or parent == "" then
			return nil
		end
		current = parent
	end
end

--- Build a project context from a known root.
function Context.create(root: string): types.ProjectContext
	const configPath = path.format(path.join(root, Context.configFileName))
	const sherpaDir = path.format(path.join(root, ".sherpa"))

	return {
		root = root,
		sherpaDir = sherpaDir,
		distDir = path.format(path.join(sherpaDir, "dist")),
		distDevDir = path.format(path.join(sherpaDir, "dist-dev")),
		sourcemapPath = path.format(path.join(root, "sourcemap.json")),
		buildProjectPath = path.format(path.join(sherpaDir, "build.project.json")),
		devProjectPath = path.format(path.join(sherpaDir, "dev.project.json")),
		globalTypesPath = path.format(path.join(sherpaDir, "globalTypes.d.luau")),
		statePath = path.format(path.join(sherpaDir, "state.json")),
		configPath = configPath,
		config = config.load(configPath),
		isWindows = platform.win32,
	}
end

--- Find the project from `startDir` (the current directory by default) and build the context.
function Context.discover(startDir: string?): types.ProjectContext
	const root = Context.findRoot(startDir)
	if root == nil then
		errors.config("sherpa.toml not found. Run 'sherpa init' to create a project.")
	end

	return Context.create(root :: string)
end

--- Path inside the project root.
function Context.pathOf(ctx: types.ProjectContext, ...: string): string
	return path.format(path.join(ctx.root, ...))
end

--- Absolute path to the project sources.
function Context.srcPath(ctx: types.ProjectContext): string
	return Context.pathOf(ctx, ctx.config.project.src)
end

--- Absolute path to the runtime entrypoint (`project.entry`, `src/main.luau` by default).
function Context.entryPath(ctx: types.ProjectContext): string
	return Context.pathOf(ctx, ctx.config.project.entry)
end

--- Absolute path to the `.vscode` directory.
function Context.vscodeDir(ctx: types.ProjectContext): string
	return Context.pathOf(ctx, ".vscode")
end

return table.freeze(Context)
