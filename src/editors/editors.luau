--!strict
-- Автодетекция редактора и роутинг по `editor.type`.

local path = require("@std/path")

local context = require("@core/context")
local fsExtra = require("@utils/fs_extra")
local ui = require("@utils/ui")
local vscode = require("@editors/vscode")
local types = require("@src/types")

local Editors = {}

--- Определить редактор проекта. Явная настройка в `sherpa.toml` имеет приоритет.
function Editors.detect(ctx: types.ProjectContext): types.EditorType
	if ctx.config.editor.type ~= "none" then
		return ctx.config.editor.type
	end

	if vscode.detect(ctx) then
		return "vscode"
	end

	if fsExtra.isDir(context.pathOf(ctx, ".zed")) then
		return "zed"
	end

	if fsExtra.isDir(context.pathOf(ctx, ".nvim")) then
		return "neovim"
	end

	return "none"
end

--- Применить настройки редактора. Возвращает `true`, если что-то изменилось.
function Editors.sync(ctx: types.ProjectContext): boolean
	local editorType = Editors.detect(ctx)

	if editorType == "vscode" then
		return vscode.sync(ctx)
	end

	if editorType == "zed" or editorType == "neovim" then
		ui.warn(`настройка редактора "{editorType}" появится в v0.2, пропускаю`)
	end

	return false
end

--- Проверить настройки редактора (для `doctor`).
function Editors.validate(ctx: types.ProjectContext): (boolean, string?)
	local editorType = Editors.detect(ctx)
	if editorType == "vscode" then
		return vscode.validate(ctx)
	end
	return true, nil
end

--- Путь к файлу настроек редактора, если он известен.
function Editors.settingsPath(ctx: types.ProjectContext): string?
	if Editors.detect(ctx) == "vscode" then
		return path.format(path.join(context.vscodeDir(ctx), "settings.json"))
	end
	return nil
end

return table.freeze(Editors)
