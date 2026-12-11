--!strict
-- Разбор аргументов командной строки: подкоманда, позиционные аргументы и флаги.

export type ParsedArgs = {
	command: string?,
	positionals: { string },
	flags: { [string]: string },
	passthrough: { string },
}

local Args = {}

--- Разобрать `process.args`.
---
--- Поддерживается: `--name`, `--name=value`, `--` (дальше — дословно в `passthrough`).
function Args.parse(argv: { string }): ParsedArgs
	local parsed: ParsedArgs = {
		command = nil,
		positionals = {},
		flags = {},
		passthrough = {},
	}

	local index = 1
	while index <= #argv do
		local token = argv[index]

		if token == "--" then
			for rest = index + 1, #argv do
				table.insert(parsed.passthrough, argv[rest])
			end
			break
		end

		if string.sub(token, 1, 2) == "--" then
			local body = string.sub(token, 3)
			local equals = string.find(body, "=", 1, true)
			if equals then
				parsed.flags[string.sub(body, 1, equals - 1)] = string.sub(body, equals + 1)
			else
				parsed.flags[body] = "true"
			end
		elseif string.sub(token, 1, 1) == "-" and #token > 1 then
			parsed.flags[string.sub(token, 2)] = "true"
		elseif parsed.command == nil then
			parsed.command = token
		else
			table.insert(parsed.positionals, token)
		end

		index += 1
	end

	return parsed
end

--- Флаг присутствует (в том числе со значением `false`).
function Args.has(parsed: ParsedArgs, name: string): boolean
	return parsed.flags[name] ~= nil
end

--- Флаг включён (`--name` или `--name=true`).
function Args.isTrue(parsed: ParsedArgs, name: string): boolean
	local value = parsed.flags[name]
	if value == nil then
		return false
	end
	local lowered = string.lower(value)
	return lowered == "true" or lowered == "1" or lowered == "yes"
end

--- Строковое значение флага, если оно не является переключателем.
function Args.value(parsed: ParsedArgs, name: string): string?
	local value = parsed.flags[name]
	if value == nil or value == "true" then
		return nil
	end
	return value
end

--- Числовое значение флага.
function Args.number(parsed: ParsedArgs, name: string): number?
	local value = Args.value(parsed, name)
	if value == nil then
		return nil
	end
	return tonumber(value)
end

return table.freeze(Args)
