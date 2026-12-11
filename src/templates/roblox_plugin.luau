--!strict
-- Project template `roblox` + `plugin`.

local files: { [string]: string } = {
	["src/init.server.luau"] = [[
--!strict

print("[plugin] loaded")
]],
}

return table.freeze({ files = files })
