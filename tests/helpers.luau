--!strict
-- Общие помощники тестов: временные проекты и контексты.

local path = require("@std/path")

local context = require("@core/context")
local fsExtra = require("@utils/fs_extra")
local types = require("@src/types")

local Helpers = {}

--- Создать пустую песочницу в `.tmp/tests/<name>`.
function Helpers.sandbox(name: string): string
	local directory = path.format(path.join(".tmp", "tests", name))
	fsExtra.remove(directory)
	fsExtra.ensureDir(directory)
	return directory
end

--- Создать проект: `sherpa.toml` + папка `src`, вернуть контекст.
function Helpers.project(name: string, configText: string): types.ProjectContext
	local root = Helpers.sandbox(name)
	fsExtra.writeFile(path.format(path.join(root, "sherpa.toml")), configText)
	fsExtra.ensureDir(path.format(path.join(root, "src")))
	return context.create(root)
end

--- Удалить песочницу.
function Helpers.cleanup(root: string)
	fsExtra.remove(root)
end

--- Минимальный конфиг для тестов.
function Helpers.minimalConfig(runtime: string?, target: string?): string
	local lines: { string } = { "[project]", 'name = "demo"' }
	table.insert(lines, `runtime = "{runtime or "lute"}"`)
	if target then
		table.insert(lines, `target = "{target}"`)
	end
	return table.concat(lines, "\n") .. "\n"
end

return table.freeze(Helpers)
