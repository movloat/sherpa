--!strict
local test = require("@std/test")
local path = require("@std/path")

local darkluaGenerator = require("@generators/darklua")
local gitignoreGenerator = require("@generators/gitignore")
local jsonx = require("@utils/jsonx")
local luaurcGenerator = require("@generators/luaurc")
local rojoGenerator = require("@generators/rojo")
local styluaGenerator = require("@generators/stylua")
local fsExtra = require("@utils/fs_extra")
local helpers = require("@tests/helpers")

local function asTable(value: any): { [string]: any }
	return value :: { [string]: any }
end

local ROBLOX_CONFIG = [[
[project]
name = "demo"
runtime = "roblox"
target = "game"

[aliases]
shared = "src\\shared"
server = "src/server"
]]

test.suite("generator.luaurc", function(suite)
	suite:case("нормализует алиасы и включает strict", function(assert)
		local ctx = helpers.project("luaurc", ROBLOX_CONFIG)
		fsExtra.ensureDir(path.format(path.join(ctx.root, "roblox_packages")))

		local decoded = asTable(jsonx.decode(luaurcGenerator.generate(ctx)))
		local aliases = asTable(decoded.aliases)

		assert.eq(aliases.shared, "./src/shared")
		assert.eq(aliases.server, "./src/server")
		assert.eq(aliases.roblox_packages, "./roblox_packages")
		assert.eq(decoded.languageMode, "strict")

		helpers.cleanup(ctx.root)
	end)

	suite:case(
		"без пакетных директорий не добавляет лишних алиасов",
		function(assert)
			local ctx = helpers.project("luaurc-empty", ROBLOX_CONFIG)
			local decoded = asTable(jsonx.decode(luaurcGenerator.generate(ctx)))
			local aliases = asTable(decoded.aliases)

			assert.eq(aliases.roblox_packages, nil)
			helpers.cleanup(ctx.root)
		end
	)
end)

test.suite("generator.stylua", function(suite)
	suite:case("берёт дефолты из ТЗ", function(assert)
		local ctx = helpers.project("stylua", ROBLOX_CONFIG)
		local encoded = styluaGenerator.generate(ctx)

		assert.strContains(encoded, 'syntax = "Luau"')
		assert.strContains(encoded, "column_width = 120")
		assert.strContains(encoded, 'indent_type = "Tabs"')
		assert.strContains(encoded, 'line_endings = "Unix"')
		helpers.cleanup(ctx.root)
	end)

	suite:case("мерджит tools.stylua поверх дефолтов", function(assert)
		local ctx = helpers.project("stylua-override", ROBLOX_CONFIG .. [[

[tools.stylua]
column_width = 100
indent_type = "Spaces"
]])
		local encoded = styluaGenerator.generate(ctx)

		assert.strContains(encoded, "column_width = 100")
		assert.strContains(encoded, 'indent_type = "Spaces"')
		assert.strContains(encoded, 'line_endings = "Unix"')
		helpers.cleanup(ctx.root)
	end)
end)

test.suite("generator.darklua", function(suite)
	suite:case("dev содержит convert_require с sourcemap в корне", function(assert)
		local ctx = helpers.project("darklua-dev", ROBLOX_CONFIG)
		local decoded = asTable(jsonx.decode(darkluaGenerator.generateDev(ctx)))
		local rules = decoded.rules :: { any }
		local first = asTable(rules[1])

		assert.eq(first.rule, "convert_require")
		assert.eq(asTable(first.target).rojo_sourcemap, "../sourcemap.json")
		helpers.cleanup(ctx.root)
	end)

	suite:case("для lute нет конвертации require", function(assert)
		local ctx = helpers.project("darklua-lute", helpers.minimalConfig("lute", nil))
		local decoded = asTable(jsonx.decode(darkluaGenerator.generateDev(ctx)))
		assert.eq(#(decoded.rules :: { any }), 0)
		helpers.cleanup(ctx.root)
	end)

	suite:case("prod добавляет define и минификацию", function(assert)
		local ctx = helpers.project("darklua-prod", ROBLOX_CONFIG .. [[

[build.prod]
minify = true
inline_constants = false
define = { DEV = false, MODE = "prod" }
]])
		local encoded = darkluaGenerator.generateProd(ctx)

		assert.strContains(encoded, '"rule": "inject_global_value"')
		assert.strContains(encoded, '"identifier": "DEV"')
		assert.strContains(encoded, '"value": false')
		assert.strContains(encoded, '"identifier": "MODE"')
		assert.strContains(encoded, '"remove_spaces"')
		assert.strNotContains(encoded, '"compute_expression"')
		helpers.cleanup(ctx.root)
	end)
end)

test.suite("generator.rojo", function(suite)
	suite:case("game-таргет маппит существующие папки", function(assert)
		local ctx = helpers.project("rojo-game", ROBLOX_CONFIG)
		fsExtra.ensureDir(path.format(path.join(ctx.root, "src", "shared")))
		fsExtra.ensureDir(path.format(path.join(ctx.root, "src", "server")))

		local decoded = asTable(jsonx.decode(rojoGenerator.generateProject(ctx)))
		local tree = asTable(decoded.tree)
		local replicated = asTable(tree.ReplicatedStorage)
		local serverService = asTable(tree.ServerScriptService)

		assert.eq(asTable(replicated.Shared)["$path"], "src/shared")
		assert.eq(asTable(serverService.Server)["$path"], "src/server")
		helpers.cleanup(ctx.root)
	end)

	suite:case("build.project.json переписывает $path", function(assert)
		local ctx = helpers.project("rojo-build", ROBLOX_CONFIG)
		local source = jsonx.encodePretty({
			name = "demo",
			tree = {
				["$className"] = "DataModel",
				ReplicatedStorage = {
					["$className"] = "ReplicatedStorage",
					Shared = { ["$path"] = "src/shared" },
					Packages = { ["$path"] = "roblox_packages" },
				},
			},
		})

		local decoded = asTable(jsonx.decode(rojoGenerator.generateBuildProject(ctx, source)))
		local tree = asTable(decoded.tree)
		local replicated = asTable(tree.ReplicatedStorage)

		assert.eq(asTable(replicated.Shared)["$path"], "dist/shared")
		assert.eq(asTable(replicated.Packages)["$path"], "../roblox_packages")
		helpers.cleanup(ctx.root)
	end)
end)

test.suite("generator.gitignore", function(suite)
	suite:case("создаёт блок sherpa для пустого файла", function(assert)
		local encoded = gitignoreGenerator.generate(nil)
		assert.strContains(encoded, "# sherpa")
		assert.strContains(encoded, ".sherpa/")
	end)

	suite:case("идемпотентен", function(assert)
		local first = gitignoreGenerator.generate("node_modules/\n")
		local second = gitignoreGenerator.generate(first)
		assert.eq(second, first)
		assert.strContains(second, "node_modules/")
		assert.strContains(second, "build/")
	end)
end)

return true
