-- Project template `lune` + `general`.

const files: { [string]: string } = {
	["src/main.luau"] = [[
local process = require("@lune/process")

print(`Hello from {process.os}!`)
]],
}

return table.freeze({ files = files })
