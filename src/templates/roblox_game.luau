--!strict
-- Project template `roblox` + `game`.

local files: { [string]: string } = {
	["src/shared/greeting.luau"] = [[
--!strict

local Greeting = {}

function Greeting.text(name: string): string
	return `Hello, {name}!`
end

return Greeting
]],
	["src/server/main.server.luau"] = [[
--!strict

local Greeting = require("@shared/greeting")

print(Greeting.text("server"))
]],
	["src/client/main.client.luau"] = [[
--!strict

local Greeting = require("@shared/greeting")

print(Greeting.text("client"))
]],
}

return table.freeze({ files = files })
