--!strict
-- Deterministic JSON: encoding with sorted keys and safe decoding.
--
-- Note: in Lute 1.0.1 `@std/json` marks decoded tables with a service key of type
-- `userdata`. So when walking tables we ignore every key that is not a string or
-- an integer, otherwise the service marker leaks into the output.

local json = require("@std/json")

local Jsonx = {}

--- The service key Lute uses to mark decoded tables.
local function isServiceKey(key: any): boolean
	local kind = type(key)
	return kind ~= "string" and kind ~= "number"
end

--- The array length if the table is a 1..n sequence (otherwise `nil`).
local function arrayLength(value: { [any]: any }): number?
	local count = 0
	local max = 0

	for key in value do
		if not isServiceKey(key) then
			if type(key) ~= "number" or key < 1 or key ~= math.floor(key) then
				return nil
			end
			count += 1
			if key > max then
				max = key
			end
		end
	end

	if count == 0 or count ~= max then
		return nil
	end

	return count
end

--- Encode a value as compact JSON with sorted object keys.
function Jsonx.encode(value: any): string
	local kind = typeof(value)

	if kind == "nil" then
		return "null"
	elseif kind == "boolean" then
		return if value then "true" else "false"
	elseif kind == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			return "null"
		end
		if math.floor(value) == value and math.abs(value) < 1e15 then
			return string.format("%d", value)
		end
		return tostring(value)
	elseif kind == "string" then
		return json.serialize(value)
	elseif kind == "table" then
		local entries = value :: { [any]: any }
		local length = arrayLength(entries)

		if length then
			local parts: { string } = {}
			for index = 1, length do
				table.insert(parts, Jsonx.encode(entries[index]))
			end
			return "[" .. table.concat(parts, ", ") .. "]"
		end

		local keys: { string } = {}
		for key in entries do
			if type(key) == "string" then
				table.insert(keys, key :: string)
			end
		end
		table.sort(keys)

		local parts: { string } = {}
		for _, key in keys do
			table.insert(parts, json.serialize(key) .. ": " .. Jsonx.encode(entries[key]))
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	end

	return json.serialize(tostring(value))
end

--- Encode a value with indentation (2 spaces by default).
function Jsonx.encodePretty(value: any, indent: string?): string
	local base = indent or ""
	local kind = typeof(value)

	if kind ~= "table" then
		return Jsonx.encode(value)
	end

	local entries = value :: { [any]: any }
	local inner = base .. "  "
	local length = arrayLength(entries)

	if length then
		local parts: { string } = {}
		for index = 1, length do
			table.insert(parts, inner .. Jsonx.encodePretty(entries[index], inner))
		end
		return "[\n" .. table.concat(parts, ",\n") .. "\n" .. base .. "]"
	end

	local keys: { string } = {}
	for key in entries do
		if type(key) == "string" then
			table.insert(keys, key :: string)
		end
	end
	table.sort(keys)

	if #keys == 0 then
		return "{}"
	end

	local parts: { string } = {}
	for _, key in keys do
		table.insert(parts, inner .. json.serialize(key) .. ": " .. Jsonx.encodePretty(entries[key], inner))
	end
	return "{\n" .. table.concat(parts, ",\n") .. "\n" .. base .. "}"
end

--- Decode JSON. Returns `nil` if the text is empty.
function Jsonx.decode(text: string): any
	return json.deserialize(text)
end

--- Copy a decoded table, dropping Lute's service keys.
function Jsonx.sanitize(value: any): any
	if typeof(value) ~= "table" then
		return value
	end

	local source = value :: { [any]: any }
	local length = arrayLength(source)
	local copy: { [any]: any } = {}

	if length then
		for index = 1, length do
			copy[index] = Jsonx.sanitize(source[index])
		end
		return copy
	end

	for key, item in source do
		if type(key) == "string" then
			copy[key] = Jsonx.sanitize(item)
		end
	end

	return copy
end

return table.freeze(Jsonx)
