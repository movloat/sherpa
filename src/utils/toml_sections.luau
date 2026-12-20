-- Line-based edits for TOML files: replace or remove named table sections without rewriting
-- unrelated keys, comments or ordering.

const Sections = {}

const function headerPath(line: string): string?
	const trimmed = string.match(line, "^%s*(.-)%s*$") or ""
	local inner = string.match(trimmed, "^%[%[(.-)%]%]$")
	if inner == nil then
		inner = string.match(trimmed, "^%[(.-)%]$")
	end
	if inner == nil then
		return nil
	end
	return string.match(inner :: string, "^%s*(.-)%s*$")
end

const function matches(path: string, name: string, includeChildren: boolean): boolean
	if path == name then
		return true
	end
	return includeChildren and string.sub(path, 1, #name + 1) == name .. "."
end

--- Remove every section whose header is `name` (and its children when requested).
function Sections.remove(text: string, name: string, includeChildren: boolean): string
	const lines = string.split(text, "\n")
	const kept: { string } = {}
	local skipping = false

	for _, line in lines do
		const header = headerPath(line)
		if header ~= nil then
			skipping = matches(header :: string, name, includeChildren)
		end
		if not skipping then
			table.insert(kept, line)
		end
	end

	return table.concat(kept, "\n")
end

--- Replace a section with `block` (or remove it when `block` is empty), appending it at the end.
function Sections.upsert(text: string, name: string, block: string, includeChildren: boolean): string
	local cleaned = Sections.remove(text, name, includeChildren)
	cleaned = string.gsub(cleaned, "%s+$", "")

	if block == "" then
		return if cleaned == "" then "" else cleaned .. "\n"
	end

	const normalized = if string.match(block, "\n$") then block else block .. "\n"
	if cleaned == "" then
		return normalized
	end
	return cleaned .. "\n\n" .. normalized
end

--- Rename table headers `from` and `from.*` to `to` and `to.*`.
function Sections.renamePrefix(text: string, from: string, to: string): string
	const lines = string.split(text, "\n")
	local changed = false

	for index, line in lines do
		const header = headerPath(line)
		if header ~= nil then
			const path = header :: string
			if path == from then
				lines[index] = `[{to}]`
				changed = true
			elseif string.sub(path, 1, #from + 1) == from .. "." then
				lines[index] = `[{to}{string.sub(path, #from + 1)}]`
				changed = true
			end
		end
	end

	return if changed then table.concat(lines, "\n") else text
end

return table.freeze(Sections)
