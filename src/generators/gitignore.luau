--!strict
-- Генератор `.gitignore`: добавляет недостающие строки блока `# sherpa`.

local Gitignore = {}

--- Строки, которые sherpa считает обязательными в `.gitignore` проекта.
Gitignore.entries = {
	".sherpa/",
	"build/",
	"*.rbxl.lock",
	"*.rbxlx.lock",
}

Gitignore.header = "# sherpa"

local function collectLines(text: string): { [string]: boolean }
	local present: { [string]: boolean } = {}
	for line in string.gmatch(text, "[^\r\n]+") do
		local trimmed = string.match(line, "^%s*(.-)%s*$")
		if trimmed then
			present[trimmed] = true
		end
	end
	return present
end

--- Дописать недостающие строки, не трогая остальной файл.
function Gitignore.generate(existing: string?): string
	if existing == nil or string.match(existing :: string, "^%s*$") then
		local lines: { string } = { Gitignore.header }
		for _, entry in Gitignore.entries do
			table.insert(lines, entry)
		end
		return table.concat(lines, "\n") .. "\n"
	end

	local text = existing :: string
	local present = collectLines(text)

	local missing: { string } = {}
	for _, entry in Gitignore.entries do
		if not present[entry] then
			table.insert(missing, entry)
		end
	end

	if #missing == 0 then
		return text
	end

	if not string.match(text, "\n$") then
		text ..= "\n"
	end

	if not present[Gitignore.header] then
		text ..= Gitignore.header .. "\n"
	end

	for _, entry in missing do
		text ..= entry .. "\n"
	end

	return text
end

return table.freeze(Gitignore)
