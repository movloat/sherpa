--!strict
-- Filesystem operations on top of @std/fs: idempotent writes, recursive cleanup and traversal.

local fs = require("@std/fs")
local path = require("@std/path")

local FsExtra = {}

--- Whether a path exists.
function FsExtra.exists(target: string): boolean
	return fs.exists(target)
end

--- The path type, or `nil` if the path does not exist.
function FsExtra.typeOf(target: string): string?
	if not fs.exists(target) then
		return nil
	end

	local ok, kind = pcall(fs.type, target)
	if not ok then
		return nil
	end

	return tostring(kind)
end

function FsExtra.isFile(target: string): boolean
	return FsExtra.typeOf(target) == "file"
end

function FsExtra.isDir(target: string): boolean
	return FsExtra.typeOf(target) == "dir"
end

--- Read a file. Returns `nil` if the file does not exist.
function FsExtra.readFile(target: string): string?
	if not FsExtra.isFile(target) then
		return nil
	end

	local ok, contents = pcall(fs.readFileToString, target)
	if not ok then
		return nil
	end

	return contents
end

--- Read a file, raising an error if it does not exist.
function FsExtra.readFileOrFail(target: string): string
	local contents = FsExtra.readFile(target)
	if contents == nil then
		error(`file not found: {target}`, 0)
	end
	return contents
end

--- Write a file, creating all parent directories.
function FsExtra.writeFile(target: string, contents: string)
	FsExtra.ensureParent(target)
	fs.writeStringToFile(target, contents)
end

--- Write only if the contents changed. `true` - the file was rewritten.
function FsExtra.writeIfChanged(target: string, contents: string): boolean
	local current = FsExtra.readFile(target)
	if current == contents then
		return false
	end

	FsExtra.writeFile(target, contents)
	return true
end

--- Create a directory recursively.
function FsExtra.ensureDir(target: string)
	if FsExtra.isDir(target) then
		return
	end
	fs.createDirectory(target, { makeParents = true })
end

--- Create the file's parent directory.
function FsExtra.ensureParent(target: string)
	local parent = path.dirname(target)
	if parent ~= "" and parent ~= "." then
		FsExtra.ensureDir(parent)
	end
end

--- Remove a directory recursively, then create an empty one.
function FsExtra.cleanDir(target: string)
	if FsExtra.isDir(target) then
		fs.removeDirectory(target, { recursive = true })
	end
	FsExtra.ensureDir(target)
end

--- Remove a file or directory if it exists.
function FsExtra.remove(target: string)
	local kind = FsExtra.typeOf(target)
	if kind == nil then
		return
	end
	if kind == "dir" then
		fs.removeDirectory(target, { recursive = true })
	else
		fs.remove(target)
	end
end

--- All files inside a directory (recursively), as absolute paths in a stable order.
function FsExtra.listFilesRecursive(target: string): { string }
	local result: { string } = {}
	if not FsExtra.isDir(target) then
		return result
	end

	for entry in fs.walk(target, { recursive = true }) do
		local entryPath = path.format(entry)
		if FsExtra.isFile(entryPath) then
			table.insert(result, entryPath)
		end
	end

	table.sort(result)
	return result
end

--- File names in a directory (non-recursive), sorted.
function FsExtra.listNames(target: string): { string }
	local names: { string } = {}
	if not FsExtra.isDir(target) then
		return names
	end

	for _, entry in fs.listDirectory(target) do
		table.insert(names, entry.name)
	end

	table.sort(names)
	return names
end

--- Convert a path to forward slashes (Windows -> POSIX).
function FsExtra.toPosixPath(value: string): string
	return (string.gsub(value, "\\", "/"))
end

return table.freeze(FsExtra)
