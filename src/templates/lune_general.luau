--!strict
-- Шаблон проекта `lune` + `general`.

local files: { [string]: string } = {
	["src/main.luau"] = [[
--!strict

local process = require("@lune/process")

print(`Привет из {process.os}!`)
]],
}

return table.freeze({ files = files })
