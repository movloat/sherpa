--!strict
-- Точка входа тестов: подключаем наборы и отдаём управление @std/test.

local runner = require("@std/test/runner")

require("./jsonc.test")
require("./toml_writer.test")
require("./args.test")
require("./fs_extra.test")
require("./config.test")
require("./generators.test")
require("./templates.test")
require("./pipeline.test")

runner.runRegisteredTests()
