-- Project template `roblox` + `package`.

const files: { [string]: string } = {
	["src/init.luau"] = [[
local Package = {}

function Package.hello(name: string): string
	return `Hello, {name}!`
end

return Package
]],
}

return table.freeze({ files = files })
