--!strict
-- Generator for `rokit.toml`: without a project manifest, rokit shims cannot find the tools.
--
-- The pin set follows the preset (see `src/toolchain.luau`): a Lune or Lute project must not
-- install `rojo`, a Roblox project must not install a runtime it never runs. A file that sherpa
-- generated carries a marker comment and is regenerated from scratch; a hand-written file is
-- only extended with the pins it is missing, so nobody loses tools they added themselves.

local toolchain = require("@src/toolchain")
local types = require("@src/types")

local Rokit = {}

Rokit.header = "# Project tools. Managed by rokit: https://github.com/rojo-rbx/rokit"
Rokit.warning = "# Versions are chosen by sherpa; override them deliberately."
Rokit.pesdeNote =
	"# pesde is not pinned here: install it once with 'rokit add pesde-pkg/pesde' or 'pesde self install'."
Rokit.marker = "# sherpa-managed: regenerated from sherpa.toml by 'sherpa sync'."
Rokit.fileName = "rokit.toml"

local function sortedKeys(pins: { [string]: string }): { string }
	local keys: { string } = {}
	for name in pins do
		table.insert(keys, name)
	end
	table.sort(keys)
	return keys
end

--- Whether sherpa owns the file (it carries the marker comment).
function Rokit.isManaged(text: string): boolean
	return string.find(text, Rokit.marker, 1, true) ~= nil
end

--- Generate a fresh, managed `rokit.toml` for the config.
function Rokit.generate(config: types.SherpaConfig): string
	local pins = toolchain.pinsFor(config)
	local lines: { string } = {
		Rokit.header,
		Rokit.warning,
		Rokit.pesdeNote,
		Rokit.marker,
		"",
		"[tools]",
	}
	for _, name in sortedKeys(pins) do
		table.insert(lines, `{name} = "{pins[name]}"`)
	end
	return table.concat(lines, "\n") .. "\n"
end

--- Tool names already listed in a `[tools]` section.
function Rokit.readTools(text: string): { [string]: boolean }
	local present: { [string]: boolean } = {}
	local inTools = false

	for line in string.gmatch(text, "[^\r\n]+") do
		local trimmed = string.match(line, "^%s*(.-)%s*$") or ""
		local section = string.match(trimmed, "^%[(.-)%]$")
		if section then
			inTools = section == "tools"
		elseif inTools and not string.match(trimmed, "^#") then
			local key = string.match(trimmed, "^([%w_%-%.]+)%s*=")
			if key then
				present[key] = true
			end
		end
	end

	return present
end

--- Add the missing pins to a hand-written manifest, leaving every existing line alone.
function Rokit.merge(existing: string, config: types.SherpaConfig): string
	local wanted = toolchain.pinsFor(config)
	local present = Rokit.readTools(existing)

	local missing: { string } = {}
	for _, name in sortedKeys(wanted) do
		if not present[name] then
			local pin = wanted[name]
			table.insert(missing, `{name} = "{pin}"`)
		end
	end

	if #missing == 0 then
		return existing
	end

	local text = existing
	if not string.match(text, "\n$") then
		text ..= "\n"
	end

	if not string.find(text, "[tools]", 1, true) then
		return text .. "\n[tools]\n" .. table.concat(missing, "\n") .. "\n"
	end

	-- Insert before the next section header (or at the end of the file).
	local lines: { string } = {}
	for line in string.gmatch(text, "[^\r\n]*\n") do
		table.insert(lines, line)
	end

	local toolsLine: number? = nil
	for index, line in lines do
		if string.match(line, "^%s*%[tools%]%s*$") then
			toolsLine = index
			break
		end
	end

	if toolsLine == nil then
		return text .. "\n[tools]\n" .. table.concat(missing, "\n") .. "\n"
	end

	local insertAt = #lines + 1
	for index = (toolsLine :: number) + 1, #lines do
		if string.match(lines[index], "^%s*%[") then
			insertAt = index
			break
		end
	end

	for offset, line in missing do
		table.insert(lines, insertAt + offset - 1, line .. "\n")
	end

	return table.concat(lines)
end

--- Text `sync` should write: a managed file is regenerated, anything else gets the missing pins.
function Rokit.update(existing: string?, config: types.SherpaConfig): string
	if existing == nil or string.match(existing :: string, "^%s*$") then
		return Rokit.generate(config)
	end

	local text = existing :: string
	if Rokit.isManaged(text) then
		return Rokit.generate(config)
	end

	return Rokit.merge(text, config)
end

return table.freeze(Rokit)
