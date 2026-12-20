-- Built-in presets: a single name that selects runtime, target and the extra defaults `init` uses.

const types = require("@src/types")

const Presets = {}

export type Preset = {
	name: string,
	runtime: types.Runtime,
	target: types.Target,
	description: string,
	--- Starter test runner written into `[test]`; `nil` means "no [test] section".
	testRunner: types.TestRunner?,
}

const LIST: { Preset } = {
	{
		name = "roblox-game",
		runtime = "roblox",
		target = "game",
		description = "Roblox place: Rojo + Studio sync + client/server/shared layout",
		testRunner = "rocale",
	},
	{
		name = "roblox-plugin",
		runtime = "roblox",
		target = "plugin",
		description = "Roblox Studio plugin built into a .rbxm",
		testRunner = "rocale",
	},
	{
		name = "roblox-package",
		runtime = "roblox",
		target = "package",
		description = "Roblox library published through pesde",
		testRunner = "rocale",
	},
	{
		name = "lune-app",
		runtime = "lune",
		target = "general",
		description = "Standalone Lune script or CLI",
		testRunner = "lune",
	},
	{
		name = "lune-package",
		runtime = "lune",
		target = "package",
		description = "Lune library with sourcemap-free @lune/* types",
		testRunner = "lune",
	},
	{
		name = "lute-app",
		runtime = "lute",
		target = "general",
		description = "Standalone Lute utility compiled to a native binary",
		testRunner = "lute",
	},
	{
		name = "lute-package",
		runtime = "lute",
		target = "package",
		description = "Lute library with @std/* and @lute/* types",
		testRunner = "lute",
	},
}

Presets.list = LIST

--- Look a preset up by name.
function Presets.get(name: string): Preset?
	for _, preset in LIST do
		if preset.name == name then
			return preset
		end
	end
	return nil
end

--- Names only, for help output and error messages.
function Presets.names(): { string }
	const names: { string } = {}
	for _, preset in LIST do
		table.insert(names, preset.name)
	end
	return names
end

--- "`name` (description)" lines for the wizard.
function Presets.labels(): { string }
	const labels: { string } = {}
	for _, preset in LIST do
		table.insert(labels, `{preset.name} - {preset.description}`)
	end
	return labels
end

return table.freeze(Presets)
