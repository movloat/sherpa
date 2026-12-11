--!strict
-- Project template `lute` + `general`.

local files: { [string]: string } = {
	["src/main.luau"] = [[
--!strict

local process = require("@lute/process")

print(`Hello from {process.cwd()}!`)
]],
}

return table.freeze({ files = files })
