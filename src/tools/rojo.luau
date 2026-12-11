--!strict
-- Вызовы Rojo: sourcemap, build, serve.

local errors = require("@utils/errors")
local runner = require("@tools/runner")
local types = require("@src/types")

local Rojo = {}

local function binary(): string
	local found = runner.which("rojo")
	if found == nil then
		errors.tool("rojo", "не найден в PATH")
	end
	return found :: string
end

--- Доступен ли rojo.
function Rojo.available(): boolean
	return runner.which("rojo") ~= nil
end

--- Сгенерировать `sourcemap.json` в корне проекта.
function Rojo.sourcemap(ctx: types.ProjectContext)
	runner.mustRun(
		{ binary(), "sourcemap", "default.project.json", "-o", "sourcemap.json" },
		{ cwd = ctx.root },
		"rojo sourcemap"
	)
end

--- Собрать `.rbxl`/`.rbxm` из `build.project.json`.
function Rojo.build(ctx: types.ProjectContext, output: string)
	runner.mustRun({ binary(), "build", ".sherpa/build.project.json", "-o", output }, { cwd = ctx.root }, "rojo build")
end

--- Запустить dev-сервер (inherit, блокирует вызванную нить).
function Rojo.serve(ctx: types.ProjectContext, port: number): number
	return runner.runInherit(
		{ binary(), "serve", ".sherpa/build.project.json", "--port", tostring(port) },
		{ cwd = ctx.root }
	)
end

return table.freeze(Rojo)
