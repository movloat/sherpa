-- Editor auto-detection and routing by `editor.type`.

const path = require("@std/path")

const context = require("@core/context")
const fsExtra = require("@utils/fs_extra")
const ui = require("@utils/ui")
const vscode = require("@editors/vscode")
const types = require("@src/types")

const Editors = {}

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
	const editorType = Editors.detect(ctx)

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
	const editorType = Editors.detect(ctx)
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
