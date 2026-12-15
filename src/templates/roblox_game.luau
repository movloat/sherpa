-- Project template `roblox` + `game`.

const files: { [string]: string } = {
	["src/shared/greeting.luau"] = [[
local Greeting = {}

function Greeting.text(name: string): string
	return `Hello, {name}!`
end

return Greeting
]],
	["src/server/main.server.luau"] = [[
local Greeting = require("@shared/greeting")

print(Greeting.text("server"))
]],
	["src/client/main.client.luau"] = [[
local Greeting = require("@shared/greeting")

print(Greeting.text("client"))
]],
}

return table.freeze({ files = files })
