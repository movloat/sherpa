-- Preset, toolchain, typedef and runtime-argv behaviour.
const test = require("@std/test")

const config = require("@core/config")
const helpers = require("@tests/helpers")
const lune = require("@tools/lune")
const lute = require("@tools/lute")
const presets = require("@core/presets")
const rokitGenerator = require("@generators/rokit")
const templates = require("@templates/templates")
const toolchain = require("@src/toolchain")
const typedefs = require("@core/typedefs")
const types = require("@src/types")
const vscode = require("@editors/vscode")

const function parse(text: string): types.SherpaConfig
	return config.parse(text)
end

test.suite("presets", function(suite)
	suite:case("every preset resolves to a template that exists", function(assert)
		assert.eq(#presets.list, 7)
		for _, preset in presets.list do
			assert.eq(
				templates.has(preset.runtime, preset.target),
				true,
				`{preset.name} -> {preset.runtime}/{preset.target} has a template`
			)
		end
	end)

	suite:case("looks up by name and reports the available ones", function(assert)
		const preset = presets.get("lute-app")
		assert.eq(preset ~= nil, true)
		assert.eq((preset :: any).runtime, "lute")
		assert.eq((preset :: any).target, "general")
		assert.eq(presets.get("nope"), nil)
		assert.eq(#presets.names(), 7)
	end)

	suite:case("labels carry the name and the description", function(assert)
		const labels = presets.labels()
		assert.eq(#labels, #presets.list)
		assert.strContains(labels[1], "roblox-game - ")
	end)
end)

test.suite("toolchain", function(suite)
	suite:case("a lute project pins no roblox tool", function(assert)
		const pins = toolchain.pinsFor(parse(helpers.minimalConfig("lute", nil)))

		assert.eq(pins.rojo, nil)
		assert.eq(pins.darklua, nil)
		assert.eq(pins.lute, toolchain.versions.lute)
		assert.eq(pins.stylua, toolchain.versions.stylua)
	end)

	suite:case("a lune project pins lune but not lute", function(assert)
		const pins = toolchain.pinsFor(parse(helpers.minimalConfig("lune", nil)))

		assert.eq(pins.lune, toolchain.versions.lune)
		assert.eq(pins.lute, nil)
		assert.eq(pins.rojo, nil)
	end)

	suite:case("a roblox project pins rojo and darklua", function(assert)
		const pins = toolchain.pinsFor(parse(helpers.minimalConfig("roblox", "game")))

		assert.eq(pins.rojo, toolchain.versions.rojo)
		assert.eq(pins.darklua, toolchain.versions.darklua)
		assert.eq(pins.pesde, nil)
	end)

	suite:case("the test runner is pinned, once", function(assert)
		const text = helpers.minimalConfig("roblox", "game")
			.. [[

[test]
runner = "lute"
entrypoint = "tests/run.luau"
]]
		const names = toolchain.namesFor(parse(text))
		local occurrences = 0
		for _, name in names do
			if name == "lute" then
				occurrences += 1
			end
		end

		assert.eq(occurrences, 1)
	end)

	suite:case("rocale-cli is pinned when it is the test runner", function(assert)
		const text = helpers.minimalConfig("roblox", "game")
			.. [[

[test]
runner = "rocale"
entrypoint = "tests/run.luau"

[tools.rocale]
universe_id = 123
place_id = 456
]]
		const pins = toolchain.pinsFor(parse(text))

		assert.eq(pins["rocale-cli"], toolchain.versions["rocale-cli"])
		assert.eq(toolchain.runnerBinary("rocale"), "rocale-cli")
	end)

	suite:case("presets pin only the runtime, core and test runner tools", function(assert)
		for _, preset in presets.list do
			const text = helpers.minimalConfig(preset.runtime, preset.target)
				.. `\n[test]\nrunner = "{preset.testRunner}"\nentrypoint = "tests/run.luau"\n`
			const names = toolchain.namesFor(parse(text))
			const expected: { [string]: boolean } = {}
			const function add(list: { string })
				for _, name in list do
					expected[name] = true
				end
			end

			add(toolchain.core)
			add(toolchain.byRuntime[preset.runtime] or {})
			add({ toolchain.runnerBinary(preset.testRunner :: types.TestRunner) })

			const actual: { [string]: boolean } = {}
			for _, name in names do
				assert.eq(actual[name], nil, `{preset.name}: duplicate pin {name}`)
				actual[name] = true
			end

			for name in expected do
				assert.eq(actual[name], true, `{preset.name}: missing pin {name}`)
			end
			for name in actual do
				assert.eq(expected[name], true, `{preset.name}: unexpected pin {name}`)
			end
		end
	end)

	suite:case("doctor also expects the user-level tools", function(assert)
		const names = toolchain.doctorTools(parse(helpers.minimalConfig("lute", nil)))
		assert.eq(table.find(names, "pesde") ~= nil, true)
	end)
end)

test.suite("generator.rokit", function(suite)
	suite:case("generates the pins of the preset and marks the file as managed", function(assert)
		const text = rokitGenerator.generate(parse(helpers.minimalConfig("lute", nil)))

		assert.eq(rokitGenerator.isManaged(text), true)
		assert.strContains(text, 'lute = "luau-lang/lute@')
		assert.strNotContains(text, 'rojo = "')
		assert.strNotContains(text, "darklua")
		-- No doubled blank lines from the header block.
		assert.strNotContains(text, "\n\n\n")
	end)

	suite:case("regenerates a managed file, dropping stale tools", function(assert)
		const robloxText = rokitGenerator.generate(parse(helpers.minimalConfig("roblox", "game")))
		const regenerated = rokitGenerator.update(robloxText, parse(helpers.minimalConfig("lute", nil)))

		assert.strContains(regenerated, "lute")
		assert.strNotContains(regenerated, 'rojo = "')
	end)

	suite:case("only adds missing pins to a hand-written file", function(assert)
		const handwritten = [[
# my own header
[tools]
rojo = "rojo-rbx/rojo@7.7.1"
truffle = "custom/truffle@1.0.0"
]]
		const merged = rokitGenerator.update(handwritten, parse(helpers.minimalConfig("lute", nil)))

		assert.strContains(merged, "# my own header")
		assert.strContains(merged, "truffle")
		assert.strContains(merged, "rojo")
		assert.strContains(merged, "lute")
		assert.strContains(merged, "stylua")
		assert.eq(rokitGenerator.isManaged(merged), false)
	end)

	suite:case("appends a [tools] section when the file has none", function(assert)
		const merged = rokitGenerator.update("# nothing here\n", parse(helpers.minimalConfig("lune", nil)))

		assert.strContains(merged, "[tools]")
		assert.strContains(merged, "lune")
	end)

	suite:case("keeps the sections that follow [tools]", function(assert)
		const handwritten = [[
[tools]
truffle = "custom/truffle@1.0.0"

[other]
keep = true
]]
		const merged = rokitGenerator.update(handwritten, parse(helpers.minimalConfig("lute", nil)))
		const toolsIndex = string.find(merged, "[tools]", 1, true) :: number
		const otherIndex = string.find(merged, "[other]", 1, true) :: number

		assert.eq(otherIndex > toolsIndex, true)
		assert.eq(string.find(merged, "keep = true", 1, true) ~= nil, true)
		-- The added pins stay inside `[tools]`.
		const luteIndex = string.find(merged, "lute =", 1, true)
		assert.eq(luteIndex ~= nil and luteIndex < otherIndex, true)
	end)

	suite:case("reads the tool names of a section", function(assert)
		const present = rokitGenerator.readTools('[tools]\na = "x"\nb = "y"\n\n[other]\nc = "z"\n')
		assert.eq(present.a, true)
		assert.eq(present.b, true)
		assert.eq(present.c, nil)
	end)
end)

test.suite("typedefs", function(suite)
	suite:case("picks the setup command per runtime", function(assert)
		assert.eq(typedefs.command("roblox"), nil)
		assert.eq(typedefs.command("lune") :: any, { "lune", "setup" })
		assert.eq(typedefs.command("lute") :: any, { "lute", "setup", "--with-luaurc" })
	end)

	suite:case("parses the aliases out of a setup luaurc", function(assert)
		const aliases = typedefs.parseAliases([[
{
  "aliases": {
    "lune": "~/.lune/.typedefs/0.10.5/",
    "number": 1
  }
}
]])
		assert.eq(aliases.lune, "~/.lune/.typedefs/0.10.5/")
		assert.eq(aliases.number, nil)
	end)

	suite:case("survives a broken luaurc", function(assert)
		assert.eq(next(typedefs.parseAliases("not json")), nil)
		assert.eq(next(typedefs.parseAliases("{}")), nil)
	end)
end)

test.suite("runtime argv", function(suite)
	suite:case("lute check and lint take the paths", function(assert)
		const argv = lute.checkCommand({ "src" })
		assert.eq(argv[#argv], "src")
		assert.eq(argv[#argv - 1], "check")
		const lintArgv = lute.lintCommand({ "src" })
		assert.eq(lintArgv[#lintArgv - 1], "lint")
	end)

	suite:case("lute compile names the output", function(assert)
		const argv = lute.compileCommand("src/main.luau", "build/app.exe")
		assert.eq(argv[#argv], "build/app.exe")
		assert.eq(argv[#argv - 1], "--output")
		assert.eq(argv[2], "compile")
	end)

	suite:case("lune run forwards arguments", function(assert)
		const argv = lune.runCommand("src/main.luau", { "--flag", "value" })
		assert.eq(argv[2], "run")
		assert.eq(argv[3], "src/main.luau")
		assert.eq(argv[4], "--flag")
		assert.eq(argv[5], "value")
	end)

	suite:case("lune build names the output", function(assert)
		const argv = lune.buildCommand("src/main.luau", "build/app.exe")
		assert.eq(argv[2], "build")
		assert.eq(argv[4], "-o")
		assert.eq(argv[5], "build/app.exe")
	end)
end)

test.suite("editor.vscode", function(suite)
	suite:case("recommends the Roblox extension only for Roblox", function(assert)
		const roblox = vscode.recommendedExtensions("roblox")
		assert.eq(table.find(roblox, "evaera.vscode-rojo") ~= nil, true)
		assert.eq(table.find(roblox, "johnnymorganz.luau-lsp") ~= nil, true)

		const lute = vscode.recommendedExtensions("lute")
		assert.eq(table.find(lute, "evaera.vscode-rojo"), nil)
		assert.eq(table.find(lute, "johnnymorganz.stylua") ~= nil, true)
	end)

	suite:case("builds one task per sherpa command", function(assert)
		const tasks = vscode.taskDefinitions(parse(helpers.minimalConfig("lute", nil)))
		const labels: { string } = {}
		for _, task in tasks do
			table.insert(labels, (task :: any).label)
		end

		assert.eq(#tasks, 3)
		assert.eq(table.find(labels, "sherpa: dev") ~= nil, true)
		assert.eq(table.find(labels, "sherpa: test"), nil)
	end)

	suite:case("adds a test task when [test] is configured", function(assert)
		const text = helpers.minimalConfig("lute", nil) .. [[

[test]
runner = "lute"
entrypoint = "tests/run.luau"
]]
		const tasks = vscode.taskDefinitions(parse(text))
		local found = false
		for _, task in tasks do
			if (task :: any).label == "sherpa: test" then
				found = true
			end
		end

		assert.eq(found, true)
	end)
end)

return true
