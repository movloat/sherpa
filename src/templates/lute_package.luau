--!strict
-- Project template `lute` + `package`.

local files: { [string]: string } = {
	["src/init.luau"] = [[
--!strict

local Package = {}

function Package.hello(name: string): string
	return `Hello, {name}!`
end

return Package
]],
}

return table.freeze({ files = files })
