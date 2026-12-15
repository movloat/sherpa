-- `sherpa hooks install|uninstall`: Git pre-commit hook with markers.

const path = require("@std/path")

const errors = require("@utils/errors")
const fsExtra = require("@utils/fs_extra")
const git = require("@tools/git")
const runner = require("@tools/runner")
const types = require("@src/types")
const ui = require("@utils/ui")

const Hooks = {}

Hooks.beginMarker = "# >>> sherpa hook >>>"
Hooks.endMarker = "# <<< sherpa hook <<<"
Hooks.command = "sherpa check || exit 1"

const function block(): string
	return table.concat({ Hooks.beginMarker, Hooks.command, Hooks.endMarker }, "\n")
end

const function hookPath(ctx: types.ProjectContext): string
	const hooksDir = git.hooksDir(ctx.root)
	if hooksDir == nil then
		errors.config("not a git repository: cannot install the hook")
	end

	return path.format(path.join(hooksDir :: string, "pre-commit"))
end

const function makeExecutable(target: string)
	if runner.isWindows() then
		return
	end
	runner.run({ "chmod", "+x", target })
end

const function findBlock(text: string): (number?, number?)
	const startPosition = string.find(text, Hooks.beginMarker, 1, true)
	if startPosition == nil then
		return nil, nil
	end

	const endPosition = string.find(text, Hooks.endMarker, startPosition, true)
	if endPosition == nil then
		return nil, nil
	end

	const lineEnd = string.find(text, "\n", endPosition, true)
	return startPosition, (lineEnd or #text)
end

--- Install (or update) the hook. Returns `true` if the file changed.
function Hooks.install(ctx: types.ProjectContext): boolean
	const target = hookPath(ctx)
	const existing = fsExtra.readFile(target) or ""

	const startPosition, endPosition = findBlock(existing)
	local updated: string

	if startPosition and endPosition then
		updated = string.sub(existing, 1, startPosition - 1) .. block() .. "\n" .. string.sub(existing, endPosition + 1)
	else
		local base = existing
		if base == "" then
			base = "#!/bin/sh\n"
		elseif not string.match(base, "\n$") then
			base = base .. "\n"
		end
		updated = base .. block() .. "\n"
	end

	const changed = fsExtra.writeIfChanged(target, updated)
	makeExecutable(target)
	if changed then
		ui.ok(`pre-commit hook updated: {target}`)
	else
		ui.info("pre-commit hook is already up to date")
	end
	return changed
end

--- Remove the sherpa block from the hook. Returns `true` if anything changed.
function Hooks.uninstall(ctx: types.ProjectContext): boolean
	const target = hookPath(ctx)
	const existing = fsExtra.readFile(target)
	if existing == nil then
		ui.info("pre-commit hook is missing")
		return false
	end

	const startPosition, endPosition = findBlock(existing)
	if startPosition == nil or endPosition == nil then
		ui.info("sherpa block not found in the hook")
		return false
	end

	const updated = string.sub(existing, 1, startPosition - 1) .. string.sub(existing, endPosition + 1)
	local meaningful = string.gsub(updated, "^#!.*\n", "")
	meaningful = string.gsub(meaningful, "%s", "")

	if meaningful == "" then
		fsExtra.remove(target)
		ui.ok(`pre-commit hook removed: {target}`)
		return true
	end

	fsExtra.writeFile(target, updated)
	ui.ok(`sherpa block removed, rest of the hook preserved: {target}`)
	return true
end

return table.freeze(Hooks)
