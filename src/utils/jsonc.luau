-- JSONC parsing: comments, trailing commas and surgical top-level patching.
-- Needed to edit `.vscode/settings.json` safely without losing comments.

const json = require("@std/json")
const jsonx = require("@utils/jsonx")

const Jsonc = {}

--- Replace comments with spaces while keeping the text length (byte offsets do not shift).
const function maskComments(text: string): string
	const out: { string } = {}
	local index = 1
	const length = #text
	local inString = false
	local escape = false

	while index <= length do
		const char = string.sub(text, index, index)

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
				const inner = string.sub(text, index, index)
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

--- Remove commas before `}` and `]` outside strings.
const function stripTrailingCommas(text: string): string
	const out: { string } = {}
	local index = 1
	const length = #text
	local inString = false
	local escape = false

	while index <= length do
		const char = string.sub(text, index, index)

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
				const nextChar = string.sub(text, lookahead, lookahead)
				if nextChar == " " or nextChar == "\t" or nextChar == "\r" or nextChar == "\n" then
					lookahead += 1
				else
					break
				end
			end
			const nextChar = string.sub(text, lookahead, lookahead)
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

--- Parse JSONC text.
function Jsonc.parse(text: string): any
	const cleaned = stripTrailingCommas(maskComments(text))
	if string.match(cleaned, "^%s*$") then
		return nil
	end
	return json.deserialize(cleaned)
end

const function skipWhitespace(text: string, index: number): number
	const length = #text
	while index <= length do
		const char = string.sub(text, index, index)
		if char == " " or char == "\t" or char == "\r" or char == "\n" then
			index += 1
		else
			break
		end
	end
	return index
end

--- Return the index just past the closing quote of the string that starts at `index`.
const function scanString(text: string, index: number): number
	const length = #text
	local cursor = index + 1
	local escape = false

	while cursor <= length do
		const char = string.sub(text, cursor, cursor)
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

--- Return the index just past the value that starts at `index`.
const function scanValue(text: string, index: number): number
	const length = #text
	const char = string.sub(text, index, index)

	if char == '"' then
		return scanString(text, index)
	end

	if char == "{" or char == "[" then
		local depth = 0
		local cursor = index
		while cursor <= length do
			const current = string.sub(text, cursor, cursor)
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
		const current = string.sub(text, cursor, cursor)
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

--- Find the spans of top-level values (the text must be comment-free).
const function findTopLevelSpans(masked: string): { [string]: Span }
	const spans: { [string]: Span } = {}
	const length = #masked
	const open = string.find(masked, "{", 1, true)

	if not open then
		return spans
	end

	local index = open + 1
	while index <= length do
		const char = string.sub(masked, index, index)

		if char == "}" then
			break
		elseif char == '"' then
			const stringEnd = scanString(masked, index)
			const key = string.sub(masked, index + 1, stringEnd - 2)
			const afterKey = skipWhitespace(masked, stringEnd)

			if string.sub(masked, afterKey, afterKey) == ":" then
				const valueStart = skipWhitespace(masked, afterKey + 1)
				const valueEnd = scanValue(masked, valueStart)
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

--- Update top-level keys carefully, keeping comments and formatting.
function Jsonc.patchTopLevel(text: string, updates: { [string]: any }): string
	const masked = maskComments(text)
	const spans = findTopLevelSpans(masked)
	const open = string.find(masked, "{", 1, true)

	if not open then
		return jsonx.encodePretty(updates) .. "\n"
	end

	-- Replacements first, then insertions: replacements run right to left so offsets do not shift.
	type Replacement = { from: number, to: number, with: string }
	const replacements: { Replacement } = {}
	const insertions: { string } = {}

	for key, value in updates do
		const span = spans[key]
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

		-- If a comma already precedes the closing brace (JSONC style), do not add another.
		local probe = closing - 1
		while probe > 1 do
			const char = string.sub(masked, probe, probe)
			if char == " " or char == "\t" or char == "\r" or char == "\n" then
				probe -= 1
			else
				break
			end
		end
		const hasTrailingComma = string.sub(masked, probe, probe) == ","

		local body = #spans > 0 or hasTrailingComma
		local appended = ""
		for _, insertion in insertions do
			appended ..= if body then ",\n  " .. insertion else "\n  " .. insertion
			body = true
		end
		appended ..= "\n"

		result = string.sub(result, 1, closing - 1) .. appended .. string.sub(result, closing)
	end

	-- Insertions are appended at the top-level closing brace (after every value), so the
	-- original replacement offsets stay valid when replacements are applied right to left.
	for _, replacement in replacements do
		result = string.sub(result, 1, replacement.from - 1)
			.. replacement.with
			.. string.sub(result, replacement.to + 1)
	end

	return result
end

return table.freeze(Jsonc)
