--!strict
-- Editor auto-detection and routing by `editor.type`.

local path = require("@std/path")

local context = require("@core/context")
local fsExtra = require("@utils/fs_extra")
local ui = require("@utils/ui")
local vscode = require("@editors/vscode")
local types = require("@src/types")

local Editors = {}

--- Detect the project editor. An explicit setting in `sherpa.toml` takes priority.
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

--- Apply the editor settings. Returns the relative paths that changed.
function Editors.sync(ctx: types.ProjectContext): { string }
	local editorType = Editors.detect(ctx)

	if editorType == "vscode" then
		return vscode.sync(ctx)
	end

	if editorType == "zed" or editorType == "neovim" then
		ui.warn(`editor setup for "{editorType}" is not supported yet, skipping`)
	end

	return {}
end

--- Validate the editor settings (for `doctor`).
function Editors.validate(ctx: types.ProjectContext): (boolean, string?)
	local editorType = Editors.detect(ctx)
	if editorType == "vscode" then
		return vscode.validate(ctx)
	end
	return true, nil
end

--- Path to the editor settings file, when it is known.
function Editors.settingsPath(ctx: types.ProjectContext): string?
	if Editors.detect(ctx) == "vscode" then
		return path.format(path.join(context.vscodeDir(ctx), "settings.json"))
	end
	return nil
end

return table.freeze(Editors)
