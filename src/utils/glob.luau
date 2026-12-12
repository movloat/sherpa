--!strict
-- Glob matching for `[tasks]` watch patterns.
--
-- A small, dependency-free matcher instead of a library: `*` matches within one path segment,
-- `?` matches one character inside a segment, and `**` matches any number of segments
-- (`data/**/*.json` matches `data/a.json` and `data/x/y.json`). Paths and patterns are compared
-- with forward slashes, so a Windows project and a Unix project behave the same.

local Glob = {}

--- Normalize a path or pattern: backslashes to slashes, no leading `./`, no duplicate slashes.
function Glob.normalize(value: string): string
	local normalized = string.gsub(value, "\\", "/")
	normalized = string.gsub(normalized, "^%./", "")
	normalized = string.gsub(normalized, "/+", "/")
	normalized = string.gsub(normalized, "/$", "")
	return normalized
end

local function escapeMagic(char: string): string
	-- Lua pattern magic characters; `-` is escaped too because it is the lazy quantifier.
	if string.find(char, "^[%^%$%(%)%%%.%[%]%*%+%-%?]$") then
		return "%" .. char
	end
	return char
end

--- Turn one glob segment into an anchored Lua pattern.
local function segmentPattern(segment: string): string
	local out: { string } = {}
	for index = 1, #segment do
		local char = string.sub(segment, index, index)
		if char == "*" then
			table.insert(out, "[^/]*")
		elseif char == "?" then
			table.insert(out, "[^/]")
		else
			table.insert(out, escapeMagic(char))
		end
	end
	return "^" .. table.concat(out) .. "$"
end

local function matchSegment(segment: string, name: string): boolean
	if segment == "**" then
		return true
	end
	return string.match(name, segmentPattern(segment)) ~= nil
end

local function split(value: string): { string }
	local parts: { string } = {}
	if value == "" then
		return parts
	end
	for part in string.gmatch(value, "[^/]+") do
		table.insert(parts, part)
	end
	return parts
end

--- Match the remaining segments. `**` may consume zero or more path segments.
local function matchFrom(globSegments: { string }, pathSegments: { string }, gi: number, pi: number): boolean
	if gi > #globSegments then
		return pi > #pathSegments
	end

	local segment = globSegments[gi]
	if segment == "**" then
		-- Zero segments, or swallow one and try again.
		if matchFrom(globSegments, pathSegments, gi + 1, pi) then
			return true
		end
		if pi <= #pathSegments then
			return matchFrom(globSegments, pathSegments, gi, pi + 1)
		end
		return false
	end

	if pi > #pathSegments then
		return false
	end

	if not matchSegment(segment, pathSegments[pi]) then
		return false
	end

	return matchFrom(globSegments, pathSegments, gi + 1, pi + 1)
end

--- Whether `relativePath` matches `pattern`.
function Glob.matches(pattern: string, relativePath: string): boolean
	local globSegments = split(Glob.normalize(pattern))
	local pathSegments = split(Glob.normalize(relativePath))

	-- A leading `**/` is the common "anywhere under the root" form.
	return matchFrom(globSegments, pathSegments, 1, 1)
end

--- Whether any pattern matches the path.
function Glob.matchesAny(patterns: { string }, relativePath: string): boolean
	for _, pattern in patterns do
		if Glob.matches(pattern, relativePath) then
			return true
		end
	end
	return false
end

--- Directory part of a pattern before its first wildcard, as an absolute-ish relative path.
---
--- `data/**/*.json` -> `data`, `src/*.luau` -> `src`, `*.json` -> `""` (the project root).
function Glob.staticPrefix(pattern: string): string
	local normalized = Glob.normalize(pattern)
	local parts: { string } = {}

	for segment in string.gmatch(normalized, "[^/]+") do
		if string.find(segment, "*", 1, true) or string.find(segment, "?", 1, true) then
			break
		end
		table.insert(parts, segment)
	end

	return table.concat(parts, "/")
end

return table.freeze(Glob)
