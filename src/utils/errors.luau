--!strict
-- Типизированные ошибки CLI с кодом возврата.

export type ErrorKind = "config" | "usage" | "tool" | "io" | "internal"

export type CliError = {
	__sherpa: "error",
	kind: ErrorKind,
	code: number,
	message: string,
}

local Errors = {}

--- Создать объект ошибки.
function Errors.new(kind: ErrorKind, message: string, code: number?): CliError
	return {
		__sherpa = "error",
		kind = kind,
		code = code or 1,
		message = message,
	}
end

--- Проверить, что значение — наша ошибка.
function Errors.is(value: unknown): boolean
	if typeof(value) ~= "table" then
		return false
	end

	local candidate = value :: { [string]: unknown }
	return candidate.__sherpa == "error" and type(candidate.message) == "string"
end

--- Бросить типизированную ошибку.
function Errors.raise(kind: ErrorKind, message: string, code: number?)
	error(Errors.new(kind, message, code), 0)
end

--- Преобразовать что угодно в пару (сообщение, код возврата).
function Errors.describe(value: unknown): (string, number)
	if Errors.is(value) then
		local cliError = value :: CliError
		return cliError.message, cliError.code
	end

	if typeof(value) == "table" then
		local candidate = value :: { [string]: unknown }
		if type(candidate.message) == "string" then
			return candidate.message :: string, 1
		end
	end

	return tostring(value), 1
end

--- Ошибка чтения/валидации конфига.
function Errors.config(message: string)
	Errors.raise("config", message, 1)
end

--- Ошибка использования CLI (неверные флаги, нет аргумента).
function Errors.usage(message: string)
	Errors.raise("usage", message, 2)
end

--- Внешний инструмент завершился с ошибкой.
function Errors.tool(name: string, detail: string)
	Errors.raise("tool", `{name}: {detail}`, 1)
end

--- Ошибка файловой системы.
function Errors.io(message: string)
	Errors.raise("io", message, 1)
end

return table.freeze(Errors)
