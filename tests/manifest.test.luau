const test = require("@std/test")

const manifest = require("@core/manifest")
const pkg = require("@commands/pkg")
const types = require("@src/types")

test.suite("manifest", function(suite)
	suite:case("writes explicit [tools] pins and migrates legacy option tables", function(assert)
		const before = [[
[project]
name = "demo"
runtime = "lute"

# keep this comment
[tools.stylua]
column_width = 100

[tools.rocale]
universe_id = 1
]]
		const pins: types.ToolPins = {
			stylua = "JohnnyMorganz/stylua@2.6.0",
			["luau-lsp"] = "JohnnyMorganz/luau-lsp@1.70.1",
		}
		const after = manifest.writeTools(before, pins)

		assert.strContains(after, "# keep this comment")
		assert.strContains(after, "[tool_options.stylua]")
		assert.strContains(after, "column_width = 100")
		assert.strContains(after, "[tool_options.rocale]")
		assert.strContains(after, "[tools]")
		assert.strContains(after, 'stylua = "JohnnyMorganz/stylua@2.6.0"')
		assert.strNotContains(after, "[tools.stylua]")
		assert.eq(manifest.writeTools(after, pins), after)
	end)

	suite:case("writes and preserves a [packages] block", function(assert)
		const before = [[
[project]
name = "demo"
runtime = "lute"

[scripts]
build = "echo build"
]]
		const packages: types.PackagesConfig = {
			dependencies = { signal = { name = "acme/signal", version = "^1.0.0" } },
			dev_dependencies = {},
			peer_dependencies = {},
			indices = {},
		}
		const after = manifest.writePackages(before, packages)

		assert.strContains(after, "[packages]")
		assert.strContains(after, "[packages.dependencies]")
		assert.strContains(after, "acme/signal")
		assert.strContains(after, "[scripts]")
		assert.eq(manifest.writePackages(after, packages), after)
	end)

	suite:case("writes an empty [packages] marker when there are no dependencies", function(assert)
		const empty: types.PackagesConfig = {
			dependencies = {},
			dev_dependencies = {},
			peer_dependencies = {},
			indices = {},
		}
		const after = manifest.writePackages('[project]\nname = "demo"\nruntime = "lute"\n', empty)
		assert.strContains(after, "[packages]")
	end)

	suite:case("parses the optional pkg|tool selector with pkg as the default", function(assert)
		const pkgKind, pkgArgs = pkg.parseKind({ "pkg", "pesde/foo", "--dev" })
		assert.eq(pkgKind, "pkg")
		assert.eq(table.concat(pkgArgs, " "), "pesde/foo --dev")

		const toolKind, toolArgs = pkg.parseKind({ "tool", "rojo", "--force" })
		assert.eq(toolKind, "tool")
		assert.eq(table.concat(toolArgs, " "), "rojo --force")

		const legacyKind, legacyArgs = pkg.parseKind({ "pesde/legacy" })
		assert.eq(legacyKind, "pkg")
		assert.eq(table.concat(legacyArgs, " "), "pesde/legacy")
	end)
end)

return true
