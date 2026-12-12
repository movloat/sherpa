--!strict
-- External subcommands: `sherpa <name>` runs `sherpa-<name>` when `<name>` is not built in.
--
-- Cargo's convention, so a studio can keep niche tools (deployers, uploaders, proprietary
-- linters) out of the core binary. Plugins are looked up in the project's `.sherpa/bin/` first and
-- then on `PATH`; `sherpa help` lists what was found.

local path = require("@std/path")
local process = require("@lute/process")

local fsExtra = require("@utils/fs_extra")
local runner = require("@tools/runner")

local External = {}

External.prefix = "sherpa-"

export type Found = {
	name: string,
	path: string,
}

--- Directory the project can use for its own plugins.
function External.binDir(root: string): string
	return path.format(path.join(root, ".sherpa", "bin"))
end

--- Filename candidates for a plugin on this platform.
---
--- `isWindows` is a parameter instead of a lookup so the shape can be tested on any OS.
function External.candidates(name: string, isWindows: boolean?): { string }
	local base = External.prefix .. name
	local windows = if isWindows == nil then runner.isWindows() else isWindows

	if windows then
		return { base .. ".exe", base .. ".cmd", base .. ".bat", base .. ".com", base }
	end
	return { base }
end

--- Find one plugin in the given directories.
function External.locateIn(directory: string, name: string): string?
	for _, candidate in External.candidates(name) do
		local full = path.format(path.join(directory, candidate))
		if fsExtra.isFile(full) then
			return full
		end
	end
	return nil
end

--- Find one plugin: project directory first, then `PATH`.
function External.locate(name: string, directories: { string }): string?
	for _, directory in directories do
		local found = External.locateIn(directory, name)
		if found then
			return found
		end
	end

	return runner.which(External.prefix .. name)
end

local function stripPrefix(filename: string): string?
	if string.sub(filename, 1, #External.prefix) ~= External.prefix then
		return nil
	end

	local rest = string.sub(filename, #External.prefix + 1)
	-- `sherpa-deploy.exe` -> `deploy`; a bare `sherpa` is not a plugin.
	if rest == "" then
		return nil
	end

	local extension = string.lower(path.extname(rest))
	if extension == ".exe" or extension == ".cmd" or extension == ".bat" or extension == ".com" then
		rest = string.sub(rest, 1, #rest - #extension)
	end

	if rest == "" then
		return nil
	end

	return rest
end

local function collectFrom(directory: string, found: { [string]: string })
	if not fsExtra.isDir(directory) then
		return
	end

	for _, filename in fsExtra.listNames(directory) do
		local name = stripPrefix(filename)
		if name ~= nil and found[name :: string] == nil then
			found[name :: string] = path.format(path.join(directory, filename))
		end
	end
end

--- Every discoverable plugin, `name -> path`, sorted by name.
function External.discover(directories: { string }): { Found }
	local found: { [string]: string } = {}

	for _, directory in directories do
		collectFrom(directory, found)
	end

	local pathValue = process.env.PATH or process.env.Path
	if pathValue ~= nil then
		local separator = if runner.isWindows() then ";" else ":"
		for directory in string.gmatch(pathValue, "[^" .. separator .. "]+") do
			collectFrom(directory, found)
		end
	end

	local names: { string } = {}
	for name in found do
		table.insert(names, name)
	end
	table.sort(names)

	local result: { Found } = {}
	for _, name in names do
		table.insert(result, { name = name, path = found[name] })
	end

	return result
end

return table.freeze(External)
