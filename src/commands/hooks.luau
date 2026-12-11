--!strict
-- `sherpa hooks install|uninstall`: Git pre-commit хук с маркерами.

local path = require("@std/path")

local errors = require("@utils/errors")
local fsExtra = require("@utils/fs_extra")
local git = require("@tools/git")
local runner = require("@tools/runner")
local types = require("@src/types")
local ui = require("@utils/ui")

local Hooks = {}

Hooks.beginMarker = "# >>> sherpa hook >>>"
Hooks.endMarker = "# <<< sherpa hook <<<"
Hooks.command = "sherpa check || exit 1"

local function block(): string
	return table.concat({ Hooks.beginMarker, Hooks.command, Hooks.endMarker }, "\n")
end

local function hookPath(ctx: types.ProjectContext): string
	local hooksDir = git.hooksDir(ctx.root)
	if hooksDir == nil then
		errors.config("не git-репозиторий: нельзя установить хук")
	end

	return path.format(path.join(hooksDir :: string, "pre-commit"))
end

local function makeExecutable(target: string)
	if runner.isWindows() then
		return
	end
	runner.run({ "chmod", "+x", target })
end

local function findBlock(text: string): (number?, number?)
	local startPosition = string.find(text, Hooks.beginMarker, 1, true)
	if startPosition == nil then
		return nil, nil
	end

	local endPosition = string.find(text, Hooks.endMarker, startPosition, true)
	if endPosition == nil then
		return nil, nil
	end

	local lineEnd = string.find(text, "\n", endPosition, true)
	return startPosition, (lineEnd or #text)
end

--- Установить (или обновить) хук. Возвращает `true`, если файл изменён.
function Hooks.install(ctx: types.ProjectContext): boolean
	local target = hookPath(ctx)
	local existing = fsExtra.readFile(target) or ""

	local startPosition, endPosition = findBlock(existing)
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

	local changed = fsExtra.writeIfChanged(target, updated)
	makeExecutable(target)
	if changed then
		ui.ok(`pre-commit хук обновлён: {target}`)
	else
		ui.info("pre-commit хук уже актуален")
	end
	return changed
end

--- Удалить блок sherpa из хука. Возвращает `true`, если что-то изменилось.
function Hooks.uninstall(ctx: types.ProjectContext): boolean
	local target = hookPath(ctx)
	local existing = fsExtra.readFile(target)
	if existing == nil then
		ui.info("pre-commit хук отсутствует")
		return false
	end

	local startPosition, endPosition = findBlock(existing)
	if startPosition == nil or endPosition == nil then
		ui.info("блок sherpa в хуке не найден")
		return false
	end

	local updated = string.sub(existing, 1, startPosition - 1) .. string.sub(existing, endPosition + 1)
	local meaningful = string.gsub(updated, "^#!.*\n", "")
	meaningful = string.gsub(meaningful, "%s", "")

	if meaningful == "" then
		fsExtra.remove(target)
		ui.ok(`pre-commit хук удалён: {target}`)
		return true
	end

	fsExtra.writeFile(target, updated)
	ui.ok(`блок sherpa удалён, остальной хук сохранён: {target}`)
	return true
end

return table.freeze(Hooks)
