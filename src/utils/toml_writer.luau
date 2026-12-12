--!strict
-- Luau table serializer for TOML. Deterministic key order so that
-- `writeIfChanged` does not rewrite files without changes.

export type TomlValue = string | number | boolean | { TomlValue } | { [string]: TomlValue }

local TomlWriter = {}

--- Escape a string for TOML.
local function encodeString(value: string): string
	local escaped = string.gsub(value, "\\", "\\\\")
	escaped = string.gsub(escaped, '"', '\\"')
	escaped = string.gsub(escaped, "\n", "\\n")
	escaped = string.gsub(escaped, "\r", "\\r")
	escaped = string.gsub(escaped, "\t", "\\t")
	return '"' .. escaped .. '"'
end

--- Escape a part of a dotted key (`a.b` -> `"a.b"`).
local function encodeKey(key: string): string
	if string.match(key, "^[%w_%-]+$") then
		return key
	end
	return encodeString(key)
end

local function encodeNumber(value: number): string
	if value ~= value then
		return "nan"
	end
	if value == math.huge then
		return "inf"
	end
	if value == -math.huge then
		return "-inf"
	end
	if math.floor(value) == value and math.abs(value) < 1e15 then
		return string.format("%d", value)
	end
	return tostring(value)
end

--- Check that a table is an array (a 1..n sequence).
local function isArray(value: { [any]: any }): boolean
	local count = 0
	for _ in value do
		count += 1
	end

	if count == 0 then
		return false
	end

	return #value == count
end

local function encodeScalar(value: TomlValue): string?
	local kind = type(value)

	if kind == "string" then
		return encodeString(value :: string)
	elseif kind == "number" then
		return encodeNumber(value :: number)
	elseif kind == "boolean" then
		return if value :: boolean then "true" else "false"
	end

	return nil
end

local function encodeValue(value: TomlValue): string
	local scalar = encodeScalar(value)
	if scalar then
		return scalar
	end

	if typeof(value) == "table" then
		local tableValue = value :: { [any]: any }
		local items: { string } = {}

		for _, item in tableValue do
			table.insert(items, encodeValue(item))
		end

		return "[" .. table.concat(items, ", ") .. "]"
	end

	return encodeString(tostring(value))
end

local function encodeTable(value: { [string]: TomlValue }, prefix: string, lines: { string }, isRoot: boolean)
	local scalarKeys: { string } = {}
	local tableKeys: { string } = {}

	for key, item in value do
		if typeof(item) == "table" and not isArray(item :: { [any]: any }) then
			table.insert(tableKeys, key)
		else
			table.insert(scalarKeys, key)
		end
	end

	table.sort(scalarKeys)
	table.sort(tableKeys)

	local wroteHeader = isRoot

	for _, key in scalarKeys do
		table.insert(lines, `{encodeKey(key)} = {encodeValue(value[key])}`)
		wroteHeader = true
	end

	for _, key in tableKeys do
		local sectionPath = if prefix == "" then encodeKey(key) else `{prefix}.{encodeKey(key)}`
		if #lines > 0 and (not isRoot or wroteHeader) then
			table.insert(lines, "")
		end
		table.insert(lines, `[{sectionPath}]`)
		encodeTable(value[key] :: { [string]: TomlValue }, sectionPath, lines, false)
	end
end

--- Serialize a table into TOML text (with a trailing newline).
function TomlWriter.encode(value: { [string]: TomlValue }): string
	local lines: { string } = {}
	encodeTable(value, "", lines, true)
	return table.concat(lines, "\n") .. "\n"
end

return table.freeze(TomlWriter)
