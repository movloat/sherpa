-- Test entry point: loads the suites and hands control over to @std/test.

const runner = require("@std/test/runner")

require("./jsonc.test")
require("./toml_writer.test")
require("./args.test")
require("./fs_extra.test")
require("./ui.test")
require("./config.test")
require("./generators.test")
require("./templates.test")
require("./pipeline.test")
require("./metadata.test")
require("./manifest.test")
require("./setup.test")
require("./glob.test")
require("./workflow.test")
require("./schema.test")
require("./suggest.test")
require("./completions.test")
require("./completions_install.test")

runner.runRegisteredTests()
