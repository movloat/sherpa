--!strict
-- Разбор JSONC: комментарии, висячие запятые и точечный патч верхнего уровня.
-- Нужен для безопасного редактирования `.vscode/settings.json` без потери комментариев.

local json = require("@std/json")
local jsonx = require("@utils/jsonx")

local Jsonc = {}

--- Заменить комментарии пробелами, сохранив длину текста (байтовые смещения не сдвигаются).
local function maskComments(text: string): string
	local out: { string } = {}
	local index = 1
	local length = #text
	local inString = false
	local escape = false

	while index <= length do
		local char = string.sub(text, index, index)

		if inString then
			table.insert(out, char)
			if escape then
				escape = false
			elseif char == "\\" then
				escape = true
			elseif char == '"' then
				inString = false
			end
			index += 1
		elseif char == '"' then
			inString = true
			table.insert(out, char)
			index += 1
		elseif char == "/" and string.sub(text, index + 1, index + 1) == "/" then
			while index <= length and string.sub(text, index, index) ~= "\n" do
				table.insert(out, " ")
				index += 1
			end
		elseif char == "/" and string.sub(text, index + 1, index + 1) == "*" then
			table.insert(out, " ")
			table.insert(out, " ")
			index += 2
			while index <= length do
				if string.sub(text, index, index) == "*" and string.sub(text, index + 1, index + 1) == "/" then
					table.insert(out, " ")
					table.insert(out, " ")
					index += 2
					break
				end
				local inner = string.sub(text, index, index)
				table.insert(out, if inner == "\n" then "\n" else " ")
				index += 1
			end
		else
			table.insert(out, char)
			index += 1
		end
	end

	return table.concat(out)
end

--- Удалить запятые перед `}` и `]` вне строк.
local function stripTrailingCommas(text: string): string
	local out: { string } = {}
	local index = 1
	local length = #text
	local inString = false
	local escape = false

	while index <= length do
		local char = string.sub(text, index, index)

		if inString then
			table.insert(out, char)
			if escape then
				escape = false
			elseif char == "\\" then
				escape = true
			elseif char == '"' then
				inString = false
			end
			index += 1
		elseif char == '"' then
			inString = true
			table.insert(out, char)
			index += 1
		elseif char == "," then
			local lookahead = index + 1
			while lookahead <= length do
				local nextChar = string.sub(text, lookahead, lookahead)
				if nextChar == " " or nextChar == "\t" or nextChar == "\r" or nextChar == "\n" then
					lookahead += 1
				else
					break
				end
			end
			local nextChar = string.sub(text, lookahead, lookahead)
			if nextChar ~= "}" and nextChar ~= "]" then
				table.insert(out, char)
			end
			index += 1
		else
			table.insert(out, char)
			index += 1
		end
	end

	return table.concat(out)
end

--- Разобрать JSONC-текст.
function Jsonc.parse(text: string): any
	local cleaned = stripTrailingCommas(maskComments(text))
	if string.match(cleaned, "^%s*$") then
		return nil
	end
	return json.deserialize(cleaned)
end

local function skipWhitespace(text: string, index: number): number
	local length = #text
	while index <= length do
		local char = string.sub(text, index, index)
		if char == " " or char == "\t" or char == "\r" or char == "\n" then
			index += 1
		else
			break
		end
	end
	return index
end

--- Вернуть индекс сразу после закрывающей кавычки строки, начинающейся в `index`.
local function scanString(text: string, index: number): number
	local length = #text
	local cursor = index + 1
	local escape = false

	while cursor <= length do
		local char = string.sub(text, cursor, cursor)
		if escape then
			escape = false
		elseif char == "\\" then
			escape = true
		elseif char == '"' then
			return cursor + 1
		end
		cursor += 1
	end

	return length + 1
end

--- Вернуть индекс сразу после значения, начинающегося в `index`.
local function scanValue(text: string, index: number): number
	local length = #text
	local char = string.sub(text, index, index)

	if char == '"' then
		return scanString(text, index)
	end

	if char == "{" or char == "[" then
		local depth = 0
		local cursor = index
		while cursor <= length do
			local current = string.sub(text, cursor, cursor)
			if current == '"' then
				cursor = scanString(text, cursor)
				continue
			end
			if current == "{" or current == "[" then
				depth += 1
			elseif current == "}" or current == "]" then
				depth -= 1
				if depth == 0 then
					return cursor + 1
				end
			end
			cursor += 1
		end
		return length + 1
	end

	local cursor = index
	while cursor <= length do
		local current = string.sub(text, cursor, cursor)
		if
			current == ","
			or current == "}"
			or current == "]"
			or current == " "
			or current == "\n"
			or current == "\r"
			or current == "\t"
		then
			break
		end
		cursor += 1
	end
	return cursor
end

type Span = {
	valueStart: number,
	valueEnd: number,
}

--- Найти диапазоны значений верхнего уровня (текст должен быть без комментариев).
local function findTopLevelSpans(masked: string): { [string]: Span }
	local spans: { [string]: Span } = {}
	local length = #masked
	local open = string.find(masked, "{", 1, true)

	if not open then
		return spans
	end

	local index = open + 1
	while index <= length do
		local char = string.sub(masked, index, index)

		if char == "}" then
			break
		elseif char == '"' then
			local stringEnd = scanString(masked, index)
			local key = string.sub(masked, index + 1, stringEnd - 2)
			local afterKey = skipWhitespace(masked, stringEnd)

			if string.sub(masked, afterKey, afterKey) == ":" then
				local valueStart = skipWhitespace(masked, afterKey + 1)
				local valueEnd = scanValue(masked, valueStart)
				spans[key] = { valueStart = valueStart, valueEnd = valueEnd }
				index = skipWhitespace(masked, valueEnd)
				if string.sub(masked, index, index) == "," then
					index += 1
				end
			else
				index = stringEnd
			end
		else
			index += 1
		end
	end

	return spans
end

--- Аккуратно обновить ключи верхнего уровня, сохранив комментарии и форматирование.
function Jsonc.patchTopLevel(text: string, updates: { [string]: any }): string
	local masked = maskComments(text)
	local spans = findTopLevelSpans(masked)
	local open = string.find(masked, "{", 1, true)

	if not open then
		return jsonx.encodePretty(updates) .. "\n"
	end

	-- Сначала замены, потом вставки: замены идут справа налево, чтобы смещения не поехали.
	type Replacement = { from: number, to: number, with: string }
	local replacements: { Replacement } = {}
	local insertions: { string } = {}

	for key, value in updates do
		local span = spans[key]
		if span then
			table.insert(replacements, { from = span.valueStart, to = span.valueEnd - 1, with = jsonx.encode(value) })
		else
			table.insert(insertions, json.serialize(key) .. ": " .. jsonx.encode(value))
		end
	end

	table.sort(replacements, function(a: Replacement, b: Replacement)
		return a.from > b.from
	end)

	local result = text
	for _, replacement in replacements do
		result = string.sub(result, 1, replacement.from - 1)
			.. replacement.with
			.. string.sub(result, replacement.to + 1)
	end

	if #insertions > 0 then
		local closing = 0
		for index = #masked, 1, -1 do
			if string.sub(masked, index, index) == "}" then
				closing = index
				break
			end
		end

		if closing == 0 then
			return jsonx.encodePretty(updates) .. "\n"
		end

		table.sort(insertions)

		-- Если перед закрывающей скобкой уже стоит запятая (JSONC-стиль), новую не добавляем.
		local probe = closing - 1
		while probe > 1 do
			local char = string.sub(masked, probe, probe)
			if char == " " or char == "\t" or char == "\r" or char == "\n" then
				probe -= 1
			else
				break
			end
		end
		local hasTrailingComma = string.sub(masked, probe, probe) == ","

		local body = #spans > 0 or hasTrailingComma
		local appended = ""
		for _, insertion in insertions do
			appended ..= if body then ",\n  " .. insertion else "\n  " .. insertion
			body = true
		end
		appended ..= "\n"

		result = string.sub(result, 1, closing - 1) .. appended .. string.sub(result, closing)
	end

	return result
end

return table.freeze(Jsonc)
