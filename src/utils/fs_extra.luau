--!strict
-- Файловые операции поверх @std/fs: идемпотентная запись, рекурсивная очистка и обход.

local fs = require("@std/fs")
local path = require("@std/path")

local FsExtra = {}

--- Существует ли путь.
function FsExtra.exists(target: string): boolean
	return fs.exists(target)
end

--- Тип пути или `nil`, если путь не существует.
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

--- Прочитать файл. Возвращает `nil`, если файла нет.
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

--- Прочитать файл, ошибка если его нет.
function FsExtra.readFileOrFail(target: string): string
	local contents = FsExtra.readFile(target)
	if contents == nil then
		error(`файл не найден: {target}`, 0)
	end
	return contents
end

--- Записать файл, создав все родительские директории.
function FsExtra.writeFile(target: string, contents: string)
	FsExtra.ensureParent(target)
	fs.writeStringToFile(target, contents)
end

--- Записать только если содержимое изменилось. `true` — файл перезаписан.
function FsExtra.writeIfChanged(target: string, contents: string): boolean
	local current = FsExtra.readFile(target)
	if current == contents then
		return false
	end

	FsExtra.writeFile(target, contents)
	return true
end

--- Рекурсивно создать директорию.
function FsExtra.ensureDir(target: string)
	if FsExtra.isDir(target) then
		return
	end
	fs.createDirectory(target, { makeParents = true })
end

--- Создать родительскую директорию файла.
function FsExtra.ensureParent(target: string)
	local parent = path.dirname(target)
	if parent ~= "" and parent ~= "." then
		FsExtra.ensureDir(parent)
	end
end

--- Удалить директорию рекурсивно, затем создать пустую.
function FsExtra.cleanDir(target: string)
	if FsExtra.isDir(target) then
		fs.removeDirectory(target, { recursive = true })
	end
	FsExtra.ensureDir(target)
end

--- Удалить файл или директорию, если они есть.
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

--- Все файлы внутри директории (рекурсивно), абсолютными путями и в стабильном порядке.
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

--- Имена файлов в директории (без рекурсии), отсортированы.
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

--- Перевести путь в форму с прямыми слэшами (Windows → POSIX).
function FsExtra.toPosixPath(value: string): string
	return (string.gsub(value, "\\", "/"))
end

return table.freeze(FsExtra)
