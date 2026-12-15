-- Project template `roblox` + `plugin`.

const files: { [string]: string } = {
	["src/init.server.luau"] = [[
print("[plugin] loaded")
]],
}

return table.freeze({ files = files })
