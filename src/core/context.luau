--!strict
-- Поиск корня проекта и вычисление путей контекста.

local fs = require("@std/fs")
local path = require("@std/path")
local platform = require("@std/system/platform")

local config = require("@core/config")
local errors = require("@utils/errors")
local types = require("@src/types")

local Context = {}

--- Имя файла конфига проекта.
Context.configFileName = "sherpa.toml"

--- Подняться вверх от `startDir` в поисках `sherpa.toml`.
function Context.findRoot(startDir: string?): string?
	local current = startDir or path.format(path.resolve("."))

	while true do
		local candidate = path.format(path.join(current, Context.configFileName))
		if fs.exists(candidate) then
			return current
		end

		local parent = path.dirname(current)
		if parent == current or parent == "" then
			return nil
		end
		current = parent
	end
end

--- Построить контекст проекта по известному корню.
function Context.create(root: string): types.ProjectContext
	local configPath = path.format(path.join(root, Context.configFileName))
	local sherpaDir = path.format(path.join(root, ".sherpa"))

	return {
		root = root,
		sherpaDir = sherpaDir,
		distDir = path.format(path.join(sherpaDir, "dist")),
		sourcemapPath = path.format(path.join(root, "sourcemap.json")),
		buildProjectPath = path.format(path.join(sherpaDir, "build.project.json")),
		globalTypesPath = path.format(path.join(sherpaDir, "globalTypes.d.luau")),
		statePath = path.format(path.join(sherpaDir, "state.json")),
		configPath = configPath,
		config = config.load(configPath),
		isWindows = platform.win32,
	}
end

--- Найти проект от `startDir` (по умолчанию — текущая директория) и построить контекст.
function Context.discover(startDir: string?): types.ProjectContext
	local root = Context.findRoot(startDir)
	if root == nil then
		errors.config(
			"sherpa.toml не найден. Запустите 'sherpa init', чтобы создать проект."
		)
	end

	return Context.create(root :: string)
end

--- Путь внутри корня проекта.
function Context.pathOf(ctx: types.ProjectContext, ...: string): string
	return path.format(path.join(ctx.root, ...))
end

--- Абсолютный путь к исходникам проекта.
function Context.srcPath(ctx: types.ProjectContext): string
	return Context.pathOf(ctx, ctx.config.project.src)
end

--- Абсолютный путь к директории `.vscode`.
function Context.vscodeDir(ctx: types.ProjectContext): string
	return Context.pathOf(ctx, ".vscode")
end

return table.freeze(Context)
