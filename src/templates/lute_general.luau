-- Project template `lute` + `general`.

const files: { [string]: string } = {
	["src/main.luau"] = [[
local process = require("@lute/process")

print(`Hello from {process.cwd()}!`)
]],
}

return table.freeze({ files = files })
