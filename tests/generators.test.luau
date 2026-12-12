--!strict
local test = require("@std/test")
local path = require("@std/path")

local darkluaGenerator = require("@generators/darklua")
local gitignoreGenerator = require("@generators/gitignore")
local jsonx = require("@utils/jsonx")
local luaurcGenerator = require("@generators/luaurc")
local pesdeGenerator = require("@generators/pesde")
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
	suite:case("normalizes aliases and enables strict", function(assert)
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

	suite:case("adds no extra aliases without package directories", function(assert)
		local ctx = helpers.project("luaurc-empty", ROBLOX_CONFIG)
		local decoded = asTable(jsonx.decode(luaurcGenerator.generate(ctx)))
		local aliases = asTable(decoded.aliases)

		assert.eq(aliases.roblox_packages, nil)
		helpers.cleanup(ctx.root)
	end)

	suite:case("merges the runtime typedef aliases verbatim", function(assert)
		local ctx = helpers.project("luaurc-types", helpers.minimalConfig("lute", nil))
		local generated = luaurcGenerator.generate(ctx, {
			std = "~/.lute/typedefs/1.0.1/std",
			lute = "~/.lute/typedefs/1.0.1/lute",
		})
		local aliases = asTable(asTable(jsonx.decode(generated)).aliases)

		-- A home-relative path must not be turned into a project-relative one.
		assert.eq(aliases.std, "~/.lute/typedefs/1.0.1/std")
		assert.eq(aliases.lute, "~/.lute/typedefs/1.0.1/lute")
		helpers.cleanup(ctx.root)
	end)

	suite:case("a user alias wins over a runtime typedef alias", function(assert)
		local text = helpers.minimalConfig("lute", nil) .. '\n[aliases]\nstd = "src/std"\n'
		local ctx = helpers.project("luaurc-types-conflict", text)

		local generated = luaurcGenerator.generate(ctx, { std = "~/.lute/typedefs/1.0.1/std" })
		local aliases = asTable(asTable(jsonx.decode(generated)).aliases)

		assert.eq(aliases.std, "./src/std")
		helpers.cleanup(ctx.root)
	end)
end)

test.suite("generator.stylua", function(suite)
	suite:case("uses the defaults from the spec", function(assert)
		local ctx = helpers.project("stylua", ROBLOX_CONFIG)
		local encoded = styluaGenerator.generate(ctx)

		assert.strContains(encoded, 'syntax = "Luau"')
		assert.strContains(encoded, "column_width = 120")
		assert.strContains(encoded, 'indent_type = "Tabs"')
		assert.strContains(encoded, 'line_endings = "Unix"')
		helpers.cleanup(ctx.root)
	end)

	suite:case("merges tools.stylua over the defaults", function(assert)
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
	suite:case("dev contains convert_require with a root sourcemap", function(assert)
		local ctx = helpers.project("darklua-dev", ROBLOX_CONFIG)
		local decoded = asTable(jsonx.decode(darkluaGenerator.generateDev(ctx)))
		local rules = decoded.rules :: { any }
		local first = asTable(rules[1])

		assert.eq(first.rule, "convert_require")
		assert.eq(asTable(first.target).rojo_sourcemap, "../sourcemap.json")
		helpers.cleanup(ctx.root)
	end)

	suite:case("no require conversion for lute", function(assert)
		local ctx = helpers.project("darklua-lute", helpers.minimalConfig("lute", nil))
		local decoded = asTable(jsonx.decode(darkluaGenerator.generateDev(ctx)))
		assert.eq(#(decoded.rules :: { any }), 0)
		helpers.cleanup(ctx.root)
	end)

	suite:case("prod adds defines and minification", function(assert)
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
	suite:case("game target maps existing folders", function(assert)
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

	suite:case("game tree links roblox_packages once it exists", function(assert)
		local ctx = helpers.project("rojo-packages", ROBLOX_CONFIG)
		fsExtra.ensureDir(path.format(path.join(ctx.root, "roblox_packages")))

		local decoded = asTable(jsonx.decode(rojoGenerator.generateProject(ctx)))
		local tree = asTable(decoded.tree)
		local replicated = asTable(tree.ReplicatedStorage)

		assert.eq(asTable(replicated.Packages)["$path"], "roblox_packages")
		helpers.cleanup(ctx.root)
	end)

	suite:case("mapsPath tells whether a directory is linked", function(assert)
		local linked = jsonx.encodePretty({
			name = "demo",
			tree = {
				["$className"] = "DataModel",
				ReplicatedStorage = {
					Packages = { ["$path"] = "roblox_packages" },
				},
			},
		})

		assert.eq(rojoGenerator.mapsPath(linked, "roblox_packages"), true)
		assert.eq(rojoGenerator.mapsPath(linked, "roblox_server_packages"), false)
		assert.eq(rojoGenerator.mapsPath("not json", "roblox_packages"), false)
	end)

	suite:case("build.project.json rewrites $path", function(assert)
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

	suite:case("linkPath adds the missing package node under the service", function(assert)
		local source = jsonx.encodePretty({
			name = "demo",
			tree = {
				["$className"] = "DataModel",
				ServerScriptService = { ["$className"] = "ServerScriptService" },
			},
		})

		local linked = rojoGenerator.linkPath(source, "roblox_packages") :: string
		local replicated = asTable(asTable(asTable(jsonx.decode(linked)).tree).ReplicatedStorage)

		assert.eq(asTable(replicated.Packages)["$path"], "roblox_packages")
		assert.eq(asTable(replicated)["$className"], "ReplicatedStorage")
		-- Second run is a no-op.
		assert.eq(rojoGenerator.linkPath(linked, "roblox_packages"), linked)
	end)

	suite:case("linkPath puts server packages next to the server scripts", function(assert)
		local source = jsonx.encodePretty({
			name = "demo",
			tree = {
				["$className"] = "DataModel",
				ServerScriptService = { ["$className"] = "ServerScriptService" },
			},
		})

		local linked = rojoGenerator.linkPath(source, "roblox_server_packages") :: string
		local server = asTable(asTable(asTable(jsonx.decode(linked)).tree).ServerScriptService)

		assert.eq(asTable(server.ServerPackages)["$path"], "roblox_server_packages")
		assert.eq(rojoGenerator.mapsPath(linked, "roblox_server_packages"), true)
	end)

	suite:case("linkPath handles a non-DataModel tree and bad input", function(assert)
		local source = jsonx.encodePretty({
			name = "demo",
			tree = { ["$path"] = "src" },
		})

		local linked = rojoGenerator.linkPath(source, "roblox_packages") :: string
		assert.eq(asTable(asTable(jsonx.decode(linked)).tree).Packages["$path"], "roblox_packages")
		assert.eq(rojoGenerator.linkPath("not json", "roblox_packages"), nil)
		assert.eq(rojoGenerator.linkPath(source, "luau_packages"), nil)
	end)
end)

test.suite("generator.gitignore", function(suite)
	suite:case("creates the sherpa block for an empty file", function(assert)
		local encoded = gitignoreGenerator.generate(nil)
		assert.strContains(encoded, "# sherpa")
		assert.strContains(encoded, ".sherpa/")
		assert.strContains(encoded, "roblox_packages/")
		assert.strContains(encoded, "sourcemap.json")
	end)

	suite:case("is idempotent", function(assert)
		local first = gitignoreGenerator.generate("node_modules/\n")
		local second = gitignoreGenerator.generate(first)
		assert.eq(second, first)
		assert.strContains(second, "node_modules/")
		assert.strContains(second, "build/")
	end)
end)

test.suite("generator.pesde", function(suite)
	suite:case("slugifies the project name into scope/name", function(assert)
		local ctx = helpers.project(
			"pesde-slug",
			[[
[project]
name = "My Game"
runtime = "roblox"
target = "game"
]]
		)
		assert.eq(pesdeGenerator.packageName("My Game"), "my_game/my_game")
		assert.strContains(pesdeGenerator.generate(ctx.config), 'name = "my_game/my_game"')
		helpers.cleanup(ctx.root)
	end)

	suite:case("drops a newline left by a prompt answer", function(assert)
		assert.eq(pesdeGenerator.packageName("sherpatest\n"), "sherpatest/sherpatest")
	end)

	suite:case("falls back to package when nothing usable is left", function(assert)
		assert.eq(pesdeGenerator.packageName("!!!"), "package/package")
	end)

	suite:case("declares the default index", function(assert)
		local ctx = helpers.project("pesde-index", ROBLOX_CONFIG)
		local generated = pesdeGenerator.generate(ctx.config)
		assert.strContains(generated, "[indices]")
		assert.strContains(generated, 'default = "https://github.com/pesde-pkg/index"')
		helpers.cleanup(ctx.root)
	end)

	suite:case("repairs an invalid name and keeps the rest of the manifest", function(assert)
		local ctx = helpers.project("pesde-repair", ROBLOX_CONFIG)
		local before = [=[
# scope/name: replace the scope with your own if you plan to publish the package.
name = "sherpatest\n/sherpatest\n"
version = "0.1.0"

[dependencies]
]=]

		local after, fixes = pesdeGenerator.repair(before, ctx.config)
		assert.eq(#fixes, 2)
		assert.eq(fixes[1], "name")
		assert.eq(fixes[2], "indices")
		assert.strContains(after, 'name = "demo/demo"')
		assert.strContains(after, 'version = "0.1.0"')
		assert.strContains(after, "[dependencies]")
		helpers.cleanup(ctx.root)
	end)

	suite:case("adds the default index to a manifest with dependencies", function(assert)
		local ctx = helpers.project("pesde-indices-repair", ROBLOX_CONFIG)
		local before = [=[
name = "demo/demo"
version = "0.1.0"

[dependencies]
sentinelnet = { name = "movloat/sentinelnet", version = "^3.0.0" }
]=]

		local after, fixes = pesdeGenerator.repair(before, ctx.config)
		assert.eq(#fixes, 1)
		assert.eq(fixes[1], "indices")
		assert.strContains(after, "[indices]")
		assert.strContains(after, 'default = "https://github.com/pesde-pkg/index"')
		assert.strContains(after, "movloat/sentinelnet")
		helpers.cleanup(ctx.root)
	end)

	suite:case("does not add an index to a dependency-free manifest", function(assert)
		local ctx = helpers.project("pesde-indices-skip", ROBLOX_CONFIG)
		local before = 'name = "demo/demo"\nversion = "0.1.0"\n'

		local after, fixes = pesdeGenerator.repair(before, ctx.config)
		assert.eq(#fixes, 0)
		assert.eq(after, before)
		helpers.cleanup(ctx.root)
	end)

	suite:case("leaves a valid manifest untouched", function(assert)
		local ctx = helpers.project("pesde-valid", ROBLOX_CONFIG)
		local before = [=[
name = "demo/demo"
version = "0.1.0"

[indices]
default = "https://github.com/pesde-pkg/index"

[dependencies]
sentinelnet = { name = "movloat/sentinelnet", version = "^3.0.0" }
]=]

		local after, fixes = pesdeGenerator.repair(before, ctx.config)
		assert.eq(#fixes, 0)
		assert.eq(after, before)
		helpers.cleanup(ctx.root)
	end)
end)

return true
