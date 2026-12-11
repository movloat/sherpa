--!strict
local test = require("@std/test")

local templates = require("@templates/templates")

test.suite("templates", function(suite)
	suite:case("roblox_game contains server and client entry points", function(assert)
		local files = templates.get("roblox", "game")

		assert.that(files["src/server/main.server.luau"] ~= nil)
		assert.that(files["src/client/main.client.luau"] ~= nil)
		assert.strContains(tostring(files["src/server/main.server.luau"]), 'require("@shared/greeting")')
	end)

	suite:case("lute_general is available", function(assert)
		assert.eq(templates.has("lute", "general"), true)
		local files = templates.get("lute", "general")
		assert.that(files["src/main.luau"] ~= nil)
	end)

	suite:case("the plugin template has no relative requires", function(assert)
		local files = templates.get("roblox", "plugin")
		local entry = tostring(files["src/init.server.luau"])
		assert.strNotContains(entry, "require(")
	end)
end)

return true
