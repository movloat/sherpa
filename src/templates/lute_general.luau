--!strict
-- Шаблон проекта `lute` + `general`.

local files: { [string]: string } = {
	["src/main.luau"] = [[
--!strict

local process = require("@lute/process")

print(`Привет из {process.cwd()}!`)
]],
}

return table.freeze({ files = files })
