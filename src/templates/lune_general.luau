--!strict
-- Project template `lune` + `general`.

local files: { [string]: string } = {
	["src/main.luau"] = [[
--!strict

local process = require("@lune/process")

print(`Hello from {process.os}!`)
]],
}

return table.freeze({ files = files })
