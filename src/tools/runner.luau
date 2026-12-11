--!strict
-- Универсальная обёртка над @lute/process: запуск внешних утилит и поиск бинарников в PATH.

local fs = require("@std/fs")
local process = require("@lute/process")
local types = require("@src/types")

export type RunOptions = {
	cwd: string?,
	inherit: boolean?,
	env: { [string]: string }?,
}

local Runner = {}

--- Windows?
function Runner.isWindows(): boolean
	local value = process.env.OS
	return value ~= nil and string.lower(value) == "windows_nt"
end

--- Разделитель списка PATH для текущей ОС.
local function pathSeparator(): string
	if Runner.isWindows() then
		return ";"
	end
	return ":"
end

--- Расширения, которые пробуем на Windows.
local function binaryExtensions(): { string }
	if Runner.isWindows() then
		return { "", ".exe", ".cmd", ".bat", ".com" }
	end
	return { "" }
end

--- Найти бинарник в PATH. Возвращает полный путь или `nil`.
function Runner.which(name: string): string?
	if string.find(name, "/", 1, true) or string.find(name, "\\", 1, true) then
		if fs.exists(name) and fs.type(name) == "file" then
			return name
		end
		return nil
	end

	local pathValue = process.env.PATH or process.env.Path
	if pathValue == nil then
		return nil
	end

	local separator = pathSeparator()
	local extensions = binaryExtensions()

	for directory in string.gmatch(pathValue, "[^" .. separator .. "]+") do
		for _, extension in extensions do
			local candidate = if directory == "" then name .. extension else directory .. "/" .. name .. extension
			if fs.exists(candidate) then
				local ok, kind = pcall(fs.type, candidate)
				if ok and kind == "file" then
					return candidate
				end
			end
		end
	end

	return nil
end

local function buildOptions(options: RunOptions?): process.ProcessRunOptions
	local result: process.ProcessRunOptions = {}
	if options == nil then
		return result
	end

	if options.cwd then
		result.cwd = options.cwd
	end
	if options.inherit then
		result.stdio = "inherit"
	end
	if options.env then
		result.env = options.env
	end

	return result
end

--- Запустить процесс и вернуть результат.
function Runner.run(argv: { string }, options: RunOptions?): types.RunResult
	if #argv == 0 then
		error("Runner.run: пустой список аргументов", 0)
	end

	local result = process.run(argv, buildOptions(options))

	return {
		ok = result.ok and result.exitcode == 0,
		exitcode = result.exitcode,
		stdout = result.stdout,
		stderr = result.stderr,
	}
end

--- Запустить процесс, унаследовав stdio (для интерактивных утилит и `rojo serve`).
function Runner.runInherit(argv: { string }, options: RunOptions?): number
	if #argv == 0 then
		error("Runner.runInherit: пустой список аргументов", 0)
	end

	local merged: RunOptions = {
		cwd = if options then options.cwd else nil,
		inherit = true,
		env = if options then options.env else nil,
	}
	local result = process.run(argv, buildOptions(merged))
	return result.exitcode
end

--- Первая непустая строка вывода — как правило версия инструмента.
--- `nil`, если инструмент не отвечает (например, rokit-шим без манифеста проекта).
function Runner.versionOf(name: string): string?
	local binary = Runner.which(name)
	if binary == nil then
		return nil
	end

	local result = Runner.run({ binary, "--version" })
	if not result.ok then
		return nil
	end

	local source = if result.stdout ~= "" then result.stdout else result.stderr

	for line in string.gmatch(source, "[^\r\n]+") do
		local trimmed = string.match(line, "^%s*(.-)%s*$")
		if trimmed and trimmed ~= "" then
			return trimmed
		end
	end

	return nil
end

--- Диагностика инструмента: путь, версия и хвост stderr.
function Runner.probe(name: string): (string?, string?, string?)
	local binary = Runner.which(name)
	if binary == nil then
		return nil, nil, "не найден в PATH"
	end

	local result = Runner.run({ binary, "--version" })
	if not result.ok then
		local detail = Runner.tail(if result.stderr ~= "" then result.stderr else result.stdout, 3)
		return binary, nil, detail
	end

	local source = if result.stdout ~= "" then result.stdout else result.stderr
	for line in string.gmatch(source, "[^\r\n]+") do
		local trimmed = string.match(line, "^%s*(.-)%s*$")
		if trimmed and trimmed ~= "" then
			return binary, trimmed, nil
		end
	end

	return binary, nil, "пустой ответ на --version"
end

--- Последние `maxLines` строк вывода — для сообщений об ошибках.
function Runner.tail(output: string, maxLines: number?): string
	local limit = maxLines or 8
	local lines: { string } = {}

	for line in string.gmatch(output, "[^\r\n]*[^\r\n]") do
		table.insert(lines, line)
	end

	if #lines <= limit then
		return table.concat(lines, "\n")
	end

	local sliced: { string } = {}
	for index = #lines - limit + 1, #lines do
		table.insert(sliced, lines[index])
	end
	return table.concat(sliced, "\n")
end

--- Запустить и упасть с типизированной ошибкой, если код возврата ненулевой.
function Runner.mustRun(argv: { string }, options: RunOptions?, label: string?): types.RunResult
	local result = Runner.run(argv, options)
	if result.ok then
		return result
	end

	local name = label or argv[1]
	local detail = Runner.tail(if result.stderr ~= "" then result.stderr else result.stdout)
	error(
		`{name} завершился с кодом {result.exitcode}` .. if detail ~= "" then `:\n{detail}` else "",
		0
	)
end

return table.freeze(Runner)
