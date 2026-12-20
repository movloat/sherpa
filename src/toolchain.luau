-- Tool versions that sherpa pins in `rokit.toml`, and which preset needs which tool.
--
-- The pin set follows the project preset: a Lune or Lute project must not pull `rojo` into the
-- toolchain, and a Roblox project must not install a runtime it never runs.
--
-- `pesde` is deliberately *not* pinned: rokit asks for trust on every tool it installs, and the
-- package manager is a user-level tool that also works outside a project (`pesde self install`).
-- sherpa expects it on PATH and reports it in `sherpa doctor`.

const types = require("@src/types")

const Toolchain = {}

--- Baseline versions used to seed `rokit.toml` before `rokit update` resolves the latest releases
--- during `init`, and as the offline/fallback pin set. One line per tool.
Toolchain.versions = {
	stylua = "JohnnyMorganz/stylua@2.6.0",
	darklua = "seaofvoices/darklua@0.19.0",
	["luau-lsp"] = "JohnnyMorganz/luau-lsp@1.70.1",
	rojo = "rojo-rbx/rojo@7.7.1",
	pesde = "pesde-pkg/pesde@0.7.6",
	lune = "lune-org/lune@0.10.5",
	lute = "luau-lang/lute@1.0.1-nightly.20261210",
	["rocale-cli"] = "Roblox/rocale-cli@0.1.3",
} :: { [string]: string }

--- Tools every project pins, whatever the runtime.
Toolchain.core = { "stylua", "luau-lsp" }

--- Runtime-specific additions. darklua is a Roblox-only step: it exists here to turn
--- `require("@shared/...")` into Roblox instances, and Lune/Lute resolve aliases themselves.
Toolchain.byRuntime = {
	roblox = { "rojo", "darklua" },
	lune = { "lune" },
	lute = { "lute" },
} :: { [string]: { string } }

--- Binaries sherpa expects on PATH but does not pin (`rokit install` would only add a trust prompt).
Toolchain.userTools = { "pesde" }

--- Binary name for a runner from `[test]` (`rocale` ships as `rocale-cli`).
function Toolchain.runnerBinary(runner: types.TestRunner): string
	if runner == "rocale" then
		return "rocale-cli"
	end
	return runner
end

--- Rokit pin for a binary name, when sherpa knows the tool.
function Toolchain.pinFor(binary: string): string?
	return Toolchain.versions[binary]
end

const function addMissing(target: { string }, seen: { [string]: boolean }, names: { string })
	for _, name in names do
		if not seen[name] then
			seen[name] = true
			table.insert(target, name)
		end
	end
end

--- Ordered list of tool names the given config pins in `rokit.toml`.
const function defaultNames(runtime: types.Runtime, testRunner: string?): { string }
	const result: { string } = {}
	const seen: { [string]: boolean } = {}

	addMissing(result, seen, Toolchain.core)
	addMissing(result, seen, Toolchain.byRuntime[runtime] or {})

	if testRunner ~= nil then
		const binary = Toolchain.runnerBinary(testRunner :: types.TestRunner)
		if Toolchain.versions[binary] then
			addMissing(result, seen, { binary })
		end
	end

	return result
end

--- Ordered list of tool names the given config pins in `rokit.toml`.
function Toolchain.namesFor(config: types.SherpaConfig): { string }
	if config.toolPins ~= nil then
		const names: { string } = {}
		for name in config.toolPins :: types.ToolPins do
			table.insert(names, name)
		end
		table.sort(names)
		return names
	end

	return defaultNames(config.project.runtime, if config.test then config.test.runner else nil)
end

--- Default `name -> pin` map for a preset runtime/runner, before `[tools]` overrides.
function Toolchain.defaultPinsFor(runtime: types.Runtime, testRunner: string?): { [string]: string }
	const pins: { [string]: string } = {}
	for _, name in defaultNames(runtime, testRunner) do
		const pin = Toolchain.versions[name]
		if pin then
			pins[name] = pin
		end
	end
	return pins
end

--- `name -> pin` map for the given config.
function Toolchain.pinsFor(config: types.SherpaConfig): { [string]: string }
	if config.toolPins ~= nil then
		const explicit: { [string]: string } = {}
		for name, pin in config.toolPins :: types.ToolPins do
			explicit[name] = pin
		end
		return explicit
	end

	const pins: { [string]: string } = {}
	for _, name in Toolchain.namesFor(config) do
		const pin = Toolchain.versions[name]
		if pin then
			pins[name] = pin
		end
	end
	return pins
end

--- Binaries `sherpa doctor` expects: pinned tools plus the user-level ones.
function Toolchain.doctorTools(config: types.SherpaConfig): { string }
	const result: { string } = {}
	const seen: { [string]: boolean } = {}

	addMissing(result, seen, Toolchain.namesFor(config))
	addMissing(result, seen, Toolchain.userTools)

	return result
end

--- Tools from a static list, kept for callers that only need the Roblox set.
Toolchain.tools = {
	stylua = Toolchain.versions.stylua,
	darklua = Toolchain.versions.darklua,
	["luau-lsp"] = Toolchain.versions["luau-lsp"],
	rojo = Toolchain.versions.rojo,
} :: { [string]: string }

return table.freeze(Toolchain)
