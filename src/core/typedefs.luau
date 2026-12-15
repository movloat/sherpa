-- Runtime type definitions: `lune setup` / `lute setup` plus the `.luaurc` aliases they imply.
--
-- Both runtimes ship their own typedef generator, and both write the aliases the type checker
-- needs into a `.luaurc`. sherpa owns the project `.luaurc`, so the setup runs in a scratch
-- directory under `.sherpa/` and the harvested aliases are merged into the generated file.
-- The alias values stay home-relative (`~/.lute/typedefs/<version>/std`), which keeps them
-- valid on every machine and safe to commit.

const path = require("@std/path")

const fsExtra = require("@utils/fs_extra")
const jsonc = require("@utils/jsonc")
const runner = require("@tools/runner")
const types = require("@src/types")
const ui = require("@utils/ui")

const Typedefs = {}

Typedefs.scratchDir = "typedefs"

local cache: { [string]: { [string]: string } } = {}

--- Setup argv for a runtime, or `nil` when the runtime needs no typedefs.
function Typedefs.command(runtime: types.Runtime): { string }?
	if runtime == "lune" then
		return { "lune", "setup" }
	end
	if runtime == "lute" then
		return { "lute", "setup", "--with-luaurc" }
	end
	return nil
end

--- Scratch directory the runtime setup writes its `.luaurc` into.
function Typedefs.scratchPath(sherpaDir: string): string
	return path.format(path.join(sherpaDir, Typedefs.scratchDir))
end

--- Aliases found in the setup output (`name -> target`); only string values are kept.
function Typedefs.parseAliases(configText: string): { [string]: string }
	const result: { [string]: string } = {}

	const ok, decoded = pcall(jsonc.parse, configText)
	if not ok or typeof(decoded) ~= "table" then
		return result
	end

	const aliases = (decoded :: { [string]: unknown }).aliases
	if typeof(aliases) ~= "table" then
		return result
	end

	for name, target in aliases :: { [string]: unknown } do
		if type(name) == "string" and type(target) == "string" then
			result[name :: string] = target :: string
		end
	end

	return result
end

--- Run the runtime setup once and return the aliases it wants in `.luaurc`.
---
--- Returns an empty table for Roblox (it uses `globalTypes.d.luau` instead) and when the
--- runtime binary is missing; the caller decides whether that is worth a warning.
function Typedefs.aliases(ctx: types.ProjectContext, silent: boolean?): { [string]: string }
	const runtime = ctx.config.project.runtime
	const argv = Typedefs.command(runtime)
	if argv == nil then
		return {}
	end

	const cached = cache[runtime]
	if cached then
		return cached
	end

	const binary = runner.which(argv[1])
	if binary == nil then
		if not silent then
			ui.warn(`{argv[1]} not found in PATH - editor types for {runtime} are not configured`)
		end
		return {}
	end

	const scratch = Typedefs.scratchPath(ctx.sherpaDir)
	fsExtra.remove(scratch)
	fsExtra.ensureDir(scratch)

	const command: { string } = { binary }
	for index = 2, #argv do
		table.insert(command, argv[index])
	end

	const ok = pcall(function()
		return runner.run(command, { cwd = scratch })
	end)
	const aliasFile = path.format(path.join(scratch, ".luaurc"))
	const text = fsExtra.readFile(aliasFile)

	fsExtra.remove(scratch)

	if not ok or text == nil then
		if not silent then
			ui.warn(`could not generate {runtime} typedefs; run '{table.concat(argv, " ")}' manually`)
		end
		return {}
	end

	const aliases = Typedefs.parseAliases(text :: string)
	cache[runtime] = aliases

	return aliases
end

--- Forget cached aliases (tests, and after a toolchain upgrade).
function Typedefs.resetCache()
	cache = {}
end

return table.freeze(Typedefs)
