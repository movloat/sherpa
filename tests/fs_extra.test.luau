--!strict
local test = require("@std/test")
local path = require("@std/path")
local fsExtra = require("@utils/fs_extra")

local sandbox = path.format(path.join(".tmp", "test-fs-extra"))

test.suite("fs_extra", function(suite)
	suite:beforeAll(function()
		fsExtra.remove(sandbox)
		fsExtra.ensureDir(sandbox)
	end)

	suite:afterAll(function()
		fsExtra.remove(sandbox)
	end)

	suite:case("writeIfChanged пишет только при изменении", function(assert)
		local target = path.format(path.join(sandbox, "nested", "file.txt"))

		assert.eq(fsExtra.writeIfChanged(target, "one"), true)
		assert.eq(fsExtra.writeIfChanged(target, "one"), false)
		assert.eq(fsExtra.writeIfChanged(target, "two"), true)
		assert.eq(fsExtra.readFile(target), "two")
	end)

	suite:case("readFile возвращает nil для отсутствующего файла", function(assert)
		assert.eq(fsExtra.readFile(path.format(path.join(sandbox, "absent.txt"))), nil)
	end)

	suite:case("listFilesRecursive находит вложенные файлы", function(assert)
		fsExtra.writeFile(path.format(path.join(sandbox, "a", "b", "deep.luau")), "return nil")
		fsExtra.writeFile(path.format(path.join(sandbox, "top.luau")), "return nil")

		-- nested/file.txt из предыдущего кейса + deep.luau + top.luau
		local files = fsExtra.listFilesRecursive(sandbox)
		assert.eq(#files, 3)
	end)

	suite:case("cleanDir очищает и создаёт директорию заново", function(assert)
		fsExtra.writeFile(path.format(path.join(sandbox, "junk.txt")), "x")
		fsExtra.cleanDir(sandbox)

		assert.eq(fsExtra.isDir(sandbox), true)
		assert.eq(#fsExtra.listNames(sandbox), 0)
	end)

	suite:case("toPosixPath заменяет обратные слэши", function(assert)
		assert.eq(fsExtra.toPosixPath("a\\b\\c"), "a/b/c")
	end)
end)

return true
