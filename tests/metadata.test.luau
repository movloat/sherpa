const test = require("@std/test")
const path = require("@std/path")

const helpers = require("@tests/helpers")
const jsonx = require("@utils/jsonx")
const metadata = require("@core/metadata")
const state = require("@core/state")

const function asTable(value: any): { [string]: any }
	return value :: { [string]: any }
end

const ROBLOX_CONFIG = helpers.minimalConfig("roblox", "game")
	.. [[

[plugins.deploy]
universe_id = 123
place_id = 456
channel = "production"
flags = { beta = true }
]]

test.suite("metadata", function(suite)
	suite:case("normalizes config, plugins and absolute paths", function(assert)
		const ctx = helpers.project("metadata-build", ROBLOX_CONFIG)
		const document = metadata.build(ctx)

		assert.eq(document.format_version, 1)
		assert.eq(document.project.name, "demo")
		assert.eq(document.project.runtime, "roblox")
		assert.eq(document.paths.root, path.format(path.resolve(ctx.root)))
		assert.eq(document.paths.manifest, path.format(path.resolve(ctx.configPath)))
		assert.eq(document.paths.src_dir, path.format(path.resolve(ctx.root, "src")))
		assert.eq(document.paths.entry, path.format(path.resolve(ctx.root, "src/main.server.luau")))
		assert.eq(asTable(document.plugins.deploy).place_id, 456)
		assert.eq(document.tool_pins.rojo ~= nil, true)
		assert.eq(document.packages, nil)

		const encoded = metadata.json(ctx)
		assert.eq(encoded, metadata.json(ctx))

		const decoded = asTable(jsonx.decode(encoded))
		assert.eq(decoded.format_version, 1)
		assert.eq(asTable(asTable(decoded.plugins).deploy).channel, "production")
		assert.eq(asTable(decoded.paths).root, document.paths.root)

		helpers.cleanup(ctx.root)
	end)

	suite:case("injects project context and the selected plugin config", function(assert)
		const ctx = helpers.project("metadata-env", ROBLOX_CONFIG)
		const env = metadata.environment(ctx, "deploy", "bin/sherpa")

		assert.eq(env.SHERPA_MANIFEST_PATH, path.format(path.resolve(ctx.configPath)))
		assert.eq(env.SHERPA_PROJECT_ROOT, path.format(path.resolve(ctx.root)))
		assert.eq(env.SHERPA_PROJECT_NAME, "demo")
		assert.eq(env.SHERPA_RUNTIME, "roblox")
		assert.eq(env.SHERPA_TARGET, "game")
		assert.eq(env.SHERPA_SRC_DIR, path.format(path.resolve(ctx.root, "src")))
		assert.eq(env.SHERPA_ENTRY, path.format(path.resolve(ctx.root, "src/main.server.luau")))
		assert.eq(env.SHERPA_CACHE_DIR, path.format(path.resolve(ctx.root, ".sherpa")))
		assert.eq(env.SHERPA_SOURCEMAP_PATH, path.format(path.resolve(ctx.root, "sourcemap.json")))
		assert.eq(env.SHERPA_BIN, path.format(path.resolve("bin/sherpa")))
		assert.eq(env.SHERPA_SYNC_NEEDED, "1")

		const pluginConfig = asTable(jsonx.decode(env.SHERPA_PLUGIN_CONFIG))
		assert.eq(pluginConfig.universe_id, 123)
		assert.eq(pluginConfig.place_id, 456)
		assert.eq(asTable(pluginConfig.flags).beta, true)

		state.markSynced(ctx)
		assert.eq(metadata.environment(ctx, "deploy", "bin/sherpa").SHERPA_SYNC_NEEDED, "0")

		helpers.cleanup(ctx.root)
	end)

	suite:case("gives a missing plugin an empty config and omits sourcemap for Lune/Lute", function(assert)
		const ctx = helpers.project("metadata-env-lute", helpers.minimalConfig("lute"))
		const env = metadata.environment(ctx, "deploy", "bin/sherpa")

		assert.eq(env.SHERPA_PLUGIN_CONFIG, "{}")
		assert.eq(env.SHERPA_SOURCEMAP_PATH, nil)

		helpers.cleanup(ctx.root)
	end)
end)

return true
