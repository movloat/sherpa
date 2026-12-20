const test = require("@std/test")
const path = require("@std/path")

const darkluaGenerator = require("@generators/darklua")
const gitignoreGenerator = require("@generators/gitignore")
const jsonx = require("@utils/jsonx")
const luaurcGenerator = require("@generators/luaurc")
const pesdeGenerator = require("@generators/pesde")
const rojoGenerator = require("@generators/rojo")
const styluaGenerator = require("@generators/stylua")
const fsExtra = require("@utils/fs_extra")
const helpers = require("@tests/helpers")
const types = require("@src/types")

const function asTable(value: any): { [string]: any }
	return value :: { [string]: any }
end

const ROBLOX_CONFIG = [[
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
		const ctx = helpers.project("luaurc", ROBLOX_CONFIG)
		fsExtra.ensureDir(path.format(path.join(ctx.root, "roblox_packages")))
		fsExtra.ensureDir(path.format(path.join(ctx.root, "roblox_server_packages")))

		const decoded = asTable(jsonx.decode(luaurcGenerator.generate(ctx)))
		const aliases = asTable(decoded.aliases)

		assert.eq(aliases.shared, "./src/shared")
		assert.eq(aliases.server, "./src/server")
		assert.eq(aliases.roblox_packages, "./roblox_packages")
		assert.eq(aliases.pkg, "./roblox_packages")
		assert.eq(aliases.roblox_server_packages, "./roblox_server_packages")
		assert.eq(aliases.spkg, "./roblox_server_packages")
		assert.eq(decoded.languageMode, "strict")

		helpers.cleanup(ctx.root)
	end)

	suite:case("adds no extra aliases without package directories", function(assert)
		const ctx = helpers.project("luaurc-empty", ROBLOX_CONFIG)
		const decoded = asTable(jsonx.decode(luaurcGenerator.generate(ctx)))
		const aliases = asTable(decoded.aliases)

		assert.eq(aliases.roblox_packages, nil)
		assert.eq(aliases.pkg, nil)
		assert.eq(aliases.spkg, nil)
		helpers.cleanup(ctx.root)
	end)

	suite:case("short package aliases are only added for the Roblox runtime", function(assert)
		const ctx = helpers.project("luaurc-non-roblox", helpers.minimalConfig("lute", nil))
		fsExtra.ensureDir(path.format(path.join(ctx.root, "roblox_packages")))
		fsExtra.ensureDir(path.format(path.join(ctx.root, "roblox_server_packages")))

		const aliases = asTable(asTable(jsonx.decode(luaurcGenerator.generate(ctx))).aliases)

		assert.eq(aliases.roblox_packages, "./roblox_packages")
		assert.eq(aliases.pkg, nil)
		assert.eq(aliases.spkg, nil)
		helpers.cleanup(ctx.root)
	end)

	suite:case("a user alias wins over the short package alias", function(assert)
		const text = '[project]\nname = "demo"\nruntime = "roblox"\ntarget = "game"\n\n[aliases]\npkg = "src/custom"\n'
		const ctx = helpers.project("luaurc-pkg-conflict", text)
		fsExtra.ensureDir(path.format(path.join(ctx.root, "roblox_packages")))

		const aliases = asTable(asTable(jsonx.decode(luaurcGenerator.generate(ctx))).aliases)

		assert.eq(aliases.pkg, "./src/custom")
		assert.eq(aliases.roblox_packages, "./roblox_packages")
		helpers.cleanup(ctx.root)
	end)

	suite:case("merges the runtime typedef aliases verbatim", function(assert)
		const ctx = helpers.project("luaurc-types", helpers.minimalConfig("lute", nil))
		const generated = luaurcGenerator.generate(ctx, {
			std = "~/.lute/typedefs/1.0.1/std",
			lute = "~/.lute/typedefs/1.0.1/lute",
		})
		const aliases = asTable(asTable(jsonx.decode(generated)).aliases)

		-- A home-relative path must not be turned into a project-relative one.
		assert.eq(aliases.std, "~/.lute/typedefs/1.0.1/std")
		assert.eq(aliases.lute, "~/.lute/typedefs/1.0.1/lute")
		helpers.cleanup(ctx.root)
	end)

	suite:case("a user alias wins over a runtime typedef alias", function(assert)
		const text = helpers.minimalConfig("lute", nil) .. '\n[aliases]\nstd = "src/std"\n'
		const ctx = helpers.project("luaurc-types-conflict", text)

		const generated = luaurcGenerator.generate(ctx, { std = "~/.lute/typedefs/1.0.1/std" })
		const aliases = asTable(asTable(jsonx.decode(generated)).aliases)

		assert.eq(aliases.std, "./src/std")
		helpers.cleanup(ctx.root)
	end)
end)

test.suite("generator.stylua", function(suite)
	suite:case("uses the defaults from the spec", function(assert)
		const ctx = helpers.project("stylua", ROBLOX_CONFIG)
		const encoded = styluaGenerator.generate(ctx)

		assert.strContains(encoded, 'syntax = "Luau"')
		assert.strContains(encoded, "column_width = 120")
		assert.strContains(encoded, 'indent_type = "Tabs"')
		assert.strContains(encoded, 'line_endings = "Unix"')
		helpers.cleanup(ctx.root)
	end)

	suite:case("merges tools.stylua over the defaults", function(assert)
		const ctx = helpers.project("stylua-override", ROBLOX_CONFIG .. [[

[tools.stylua]
column_width = 100
indent_type = "Spaces"
]])
		const encoded = styluaGenerator.generate(ctx)

		assert.strContains(encoded, "column_width = 100")
		assert.strContains(encoded, 'indent_type = "Spaces"')
		assert.strContains(encoded, 'line_endings = "Unix"')
		helpers.cleanup(ctx.root)
	end)
end)

test.suite("generator.darklua", function(suite)
	suite:case("dev contains convert_require with a root sourcemap", function(assert)
		const ctx = helpers.project("darklua-dev", ROBLOX_CONFIG)
		const decoded = asTable(jsonx.decode(darkluaGenerator.generateDev(ctx)))
		const rules = decoded.rules :: { any }
		const first = asTable(rules[1])

		assert.eq(first.rule, "convert_require")
		assert.eq(asTable(first.target).rojo_sourcemap, "../sourcemap.json")
		helpers.cleanup(ctx.root)
	end)

	suite:case("no require conversion for lute", function(assert)
		const ctx = helpers.project("darklua-lute", helpers.minimalConfig("lute", nil))
		const decoded = asTable(jsonx.decode(darkluaGenerator.generateDev(ctx)))
		assert.eq(#(decoded.rules :: { any }), 0)
		helpers.cleanup(ctx.root)
	end)

	suite:case("prod adds defines and minification", function(assert)
		const ctx = helpers.project("darklua-prod", ROBLOX_CONFIG .. [[

[build.prod]
minify = true
inline_constants = false
define = { DEV = false, MODE = "prod" }
]])
		const encoded = darkluaGenerator.generateProd(ctx)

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
		const ctx = helpers.project("rojo-game", ROBLOX_CONFIG)
		fsExtra.ensureDir(path.format(path.join(ctx.root, "src", "shared")))
		fsExtra.ensureDir(path.format(path.join(ctx.root, "src", "server")))

		const decoded = asTable(jsonx.decode(rojoGenerator.generateProject(ctx)))
		const tree = asTable(decoded.tree)
		const replicated = asTable(tree.ReplicatedStorage)
		const serverService = asTable(tree.ServerScriptService)

		assert.eq(asTable(replicated.Shared)["$path"], "src/shared")
		assert.eq(asTable(serverService.Server)["$path"], "src/server")
		helpers.cleanup(ctx.root)
	end)

	suite:case("game tree links roblox_packages once it exists", function(assert)
		const ctx = helpers.project("rojo-packages", ROBLOX_CONFIG)
		fsExtra.ensureDir(path.format(path.join(ctx.root, "roblox_packages")))

		const decoded = asTable(jsonx.decode(rojoGenerator.generateProject(ctx)))
		const tree = asTable(decoded.tree)
		const replicated = asTable(tree.ReplicatedStorage)

		assert.eq(asTable(replicated.Packages)["$path"], "roblox_packages")
		helpers.cleanup(ctx.root)
	end)

	suite:case("mapsPath tells whether a directory is linked", function(assert)
		const linked = jsonx.encodePretty({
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
		const ctx = helpers.project("rojo-build", ROBLOX_CONFIG)
		const source = jsonx.encodePretty({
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

		const decoded = asTable(jsonx.decode(rojoGenerator.generateBuildProject(ctx, source)))
		const tree = asTable(decoded.tree)
		const replicated = asTable(tree.ReplicatedStorage)

		assert.eq(asTable(replicated.Shared)["$path"], "dist/shared")
		assert.eq(asTable(replicated.Packages)["$path"], "../roblox_packages")
		helpers.cleanup(ctx.root)
	end)

	suite:case("linkPath adds the missing package node under the service", function(assert)
		const source = jsonx.encodePretty({
			name = "demo",
			tree = {
				["$className"] = "DataModel",
				ServerScriptService = { ["$className"] = "ServerScriptService" },
			},
		})

		const linked = rojoGenerator.linkPath(source, "roblox_packages") :: string
		const replicated = asTable(asTable(asTable(jsonx.decode(linked)).tree).ReplicatedStorage)

		assert.eq(asTable(replicated.Packages)["$path"], "roblox_packages")
		assert.eq(asTable(replicated)["$className"], "ReplicatedStorage")
		-- Second run is a no-op.
		assert.eq(rojoGenerator.linkPath(linked, "roblox_packages"), linked)
	end)

	suite:case("linkPath puts server packages next to the server scripts", function(assert)
		const source = jsonx.encodePretty({
			name = "demo",
			tree = {
				["$className"] = "DataModel",
				ServerScriptService = { ["$className"] = "ServerScriptService" },
			},
		})

		const linked = rojoGenerator.linkPath(source, "roblox_server_packages") :: string
		const server = asTable(asTable(asTable(jsonx.decode(linked)).tree).ServerScriptService)

		assert.eq(asTable(server.ServerPackages)["$path"], "roblox_server_packages")
		assert.eq(rojoGenerator.mapsPath(linked, "roblox_server_packages"), true)
	end)

	suite:case("linkPath handles a non-DataModel tree and bad input", function(assert)
		const source = jsonx.encodePretty({
			name = "demo",
			tree = { ["$path"] = "src" },
		})

		const linked = rojoGenerator.linkPath(source, "roblox_packages") :: string
		assert.eq(asTable(asTable(jsonx.decode(linked)).tree).Packages["$path"], "roblox_packages")
		assert.eq(rojoGenerator.linkPath("not json", "roblox_packages"), nil)
		assert.eq(rojoGenerator.linkPath(source, "luau_packages"), nil)
	end)
end)

test.suite("generator.gitignore", function(suite)
	suite:case("creates the sherpa block for an empty file", function(assert)
		const encoded = gitignoreGenerator.generate(nil)
		assert.strContains(encoded, "# sherpa")
		assert.strContains(encoded, ".sherpa/")
		assert.strContains(encoded, "roblox_packages/")
		assert.strContains(encoded, "sourcemap.json")
	end)

	suite:case("is idempotent", function(assert)
		const first = gitignoreGenerator.generate("node_modules/\n")
		const second = gitignoreGenerator.generate(first)
		assert.eq(second, first)
		assert.strContains(second, "node_modules/")
		assert.strContains(second, "build/")
	end)
end)

test.suite("generator.pesde", function(suite)
	suite:case("slugifies the project name into scope/name", function(assert)
		const ctx = helpers.project(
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
		const ctx = helpers.project("pesde-index", ROBLOX_CONFIG)
		const generated = pesdeGenerator.generate(ctx.config)
		assert.strContains(generated, "[indices]")
		assert.strContains(generated, 'default = "https://github.com/pesde-pkg/index"')
		helpers.cleanup(ctx.root)
	end)

	suite:case("uses the configured source and entry paths for the bin target", function(assert)
		const ctx = helpers.project(
			"pesde-paths",
			[[
[project]
name = "demo"
runtime = "lute"
src = "code"
entry = "code/cli.luau"
]]
		)
		const generated = pesdeGenerator.generate(ctx.config)
		assert.strContains(generated, 'environment = "luau"')
		assert.strContains(generated, 'bin = "code/cli.luau"')
		helpers.cleanup(ctx.root)
	end)

	suite:case("uses the configured source for a Roblox package", function(assert)
		const ctx = helpers.project(
			"pesde-roblox-package",
			[[
[project]
name = "demo"
runtime = "roblox"
target = "package"
src = "code"
]]
		)
		const generated = pesdeGenerator.generate(ctx.config)
		assert.strContains(generated, 'environment = "roblox"')
		assert.strContains(generated, 'lib = "code/init.luau"')
		assert.strContains(generated, 'build_files = ["code"]')
		helpers.cleanup(ctx.root)
	end)

	suite:case("repairs an invalid name and keeps the rest of the manifest", function(assert)
		const ctx = helpers.project("pesde-repair", ROBLOX_CONFIG)
		const before = [=[
# scope/name: replace the scope with your own if you plan to publish the package.
name = "sherpatest\n/sherpatest\n"
version = "0.1.0"

[dependencies]
]=]

		const after, fixes = pesdeGenerator.repair(before, ctx.config)
		assert.eq(#fixes, 2)
		assert.eq(fixes[1], "name")
		assert.eq(fixes[2], "indices")
		assert.strContains(after, 'name = "demo/demo"')
		assert.strContains(after, 'version = "0.1.0"')
		assert.strContains(after, "[dependencies]")
		helpers.cleanup(ctx.root)
	end)

	suite:case("adds the default index to a manifest with dependencies", function(assert)
		const ctx = helpers.project("pesde-indices-repair", ROBLOX_CONFIG)
		const before = [=[
name = "demo/demo"
version = "0.1.0"

[dependencies]
sentinelnet = { name = "movloat/sentinelnet", version = "^3.0.0" }
]=]

		const after, fixes = pesdeGenerator.repair(before, ctx.config)
		assert.eq(#fixes, 1)
		assert.eq(fixes[1], "indices")
		assert.strContains(after, "[indices]")
		assert.strContains(after, 'default = "https://github.com/pesde-pkg/index"')
		assert.strContains(after, "movloat/sentinelnet")
		helpers.cleanup(ctx.root)
	end)

	suite:case("does not add an index to a dependency-free manifest", function(assert)
		const ctx = helpers.project("pesde-indices-skip", ROBLOX_CONFIG)
		const before = 'name = "demo/demo"\nversion = "0.1.0"\n'

		const after, fixes = pesdeGenerator.repair(before, ctx.config)
		assert.eq(#fixes, 0)
		assert.eq(after, before)
		helpers.cleanup(ctx.root)
	end)

	suite:case("leaves a valid manifest untouched", function(assert)
		const ctx = helpers.project("pesde-valid", ROBLOX_CONFIG)
		const before = [=[
name = "demo/demo"
version = "0.1.0"

[indices]
default = "https://github.com/pesde-pkg/index"

[dependencies]
sentinelnet = { name = "movloat/sentinelnet", version = "^3.0.0" }
]=]

		const after, fixes = pesdeGenerator.repair(before, ctx.config)
		assert.eq(#fixes, 0)
		assert.eq(after, before)
		helpers.cleanup(ctx.root)
	end)

	suite:case("writes [packages] dependencies into the generated manifest", function(assert)
		const ctx = helpers.project(
			"pesde-packages-generate",
			[[
[project]
name = "demo"
runtime = "lute"

[packages.dependencies]
signal = { name = "acme/signal", version = "^1.0.0" }

[packages.dev_dependencies]
testkit = { name = "acme/testkit", version = "^2.0.0" }
]]
		)
		const generated = pesdeGenerator.generate(ctx.config)
		assert.strContains(generated, "[dependencies")
		assert.strContains(generated, "acme/signal")
		assert.strContains(generated, "[dev_dependencies")
		assert.strContains(generated, "acme/testkit")
		assert.strContains(generated, 'version = "^1.0.0"')
		helpers.cleanup(ctx.root)
	end)

	suite:case("applies [packages] to an existing manifest and preserves unrelated sections", function(assert)
		const ctx = helpers.project(
			"pesde-packages-apply",
			[[
[project]
name = "demo"
runtime = "lute"

[packages.dependencies]
signal = { name = "acme/signal", version = "^1.0.0" }
]]
		)
		const before = [=[
name = "demo/demo"
version = "0.1.0"

[scripts]
build = "scripts/build.luau"

[dependencies]
old = { name = "acme/old", version = "^1.0.0" }

[target]
environment = "luau"
]=]
		const after = pesdeGenerator.applyPackages(before, ctx.config)
		assert.strContains(after, "[scripts]")
		assert.strContains(after, 'build = "scripts/build.luau"')
		assert.strContains(after, "acme/signal")
		assert.strNotContains(after, "acme/old")
		assert.eq(pesdeGenerator.applyPackages(after, ctx.config), after)

		const read = pesdeGenerator.readPackages(after)
		assert.eq((read.dependencies.signal :: types.DependencySpec).name, "acme/signal")
		helpers.cleanup(ctx.root)
	end)
end)

return true
