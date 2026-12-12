--!strict
-- Tool versions that sherpa pins in `rokit.toml`, and which preset needs which tool.
--
-- The pin set follows the project preset: a Lune or Lute project must not pull `rojo` into the
-- toolchain, and a Roblox project must not install a runtime it never runs.
--
-- `pesde` is deliberately *not* pinned: rokit asks for trust on every tool it installs, and the
-- package manager is a user-level tool that also works outside a project (`pesde self install`).
-- sherpa expects it on PATH and reports it in `sherpa doctor`.

local types = require("@src/types")

local Toolchain = {}

--- Every version sherpa knows about. One line per tool, so an upgrade touches this table only.
Toolchain.versions = {
	stylua = "JohnnyMorganz/stylua@2.6.0",
	darklua = "seaofvoices/darklua@0.19.0",
	["luau-lsp"] = "JohnnyMorganz/luau-lsp@1.70.1",
	rojo = "rojo-rbx/rojo@7.7.1",
	pesde = "pesde-pkg/pesde@0.7.6",
	lune = "lune-org/lune@0.10.5",
	lute = "luau-lang/lute@1.0.1-nightly.20261210",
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
	if binary == "rocale-cli" then
		return nil
	end
	return Toolchain.versions[binary]
end

local function addMissing(target: { string }, seen: { [string]: boolean }, names: { string })
	for _, name in names do
		if not seen[name] then
			seen[name] = true
			table.insert(target, name)
		end
	end
end

--- Ordered list of tool names the given config pins in `rokit.toml`.
function Toolchain.namesFor(config: types.SherpaConfig): { string }
	local result: { string } = {}
	local seen: { [string]: boolean } = {}

	addMissing(result, seen, Toolchain.core)
	addMissing(result, seen, Toolchain.byRuntime[config.project.runtime] or {})

	if config.test then
		local binary = Toolchain.runnerBinary(config.test.runner)
		if Toolchain.versions[binary] then
			addMissing(result, seen, { binary })
		end
	end

	return result
end

--- `name -> pin` map for the given config.
function Toolchain.pinsFor(config: types.SherpaConfig): { [string]: string }
	local pins: { [string]: string } = {}
	for _, name in Toolchain.namesFor(config) do
		local pin = Toolchain.versions[name]
		if pin then
			pins[name] = pin
		end
	end
	return pins
end

--- Binaries `sherpa doctor` expects: pinned tools plus the user-level ones.
function Toolchain.doctorTools(config: types.SherpaConfig): { string }
	local result: { string } = {}
	local seen: { [string]: boolean } = {}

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
