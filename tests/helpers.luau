-- Shared test helpers: temporary projects and contexts.

const path = require("@std/path")

const context = require("@core/context")
const fsExtra = require("@utils/fs_extra")
const types = require("@src/types")

const Helpers = {}

--- Create an empty sandbox at `.tmp/tests/<name>`.
function Helpers.sandbox(name: string): string
	const directory = path.format(path.join(".tmp", "tests", name))
	fsExtra.remove(directory)
	fsExtra.ensureDir(directory)
	return directory
end

--- Create a project: `sherpa.toml` + `src` folder, return the context.
function Helpers.project(name: string, configText: string): types.ProjectContext
	const root = Helpers.sandbox(name)
	fsExtra.writeFile(path.format(path.join(root, "sherpa.toml")), configText)
	fsExtra.ensureDir(path.format(path.join(root, "src")))
	return context.create(root)
end

--- Remove the sandbox.
function Helpers.cleanup(root: string)
	fsExtra.remove(root)
end

--- Minimal config for tests.
function Helpers.minimalConfig(runtime: string?, target: string?): string
	const lines: { string } = { "[project]", 'name = "demo"' }
	table.insert(lines, `runtime = "{runtime or "lute"}"`)
	if target then
		table.insert(lines, `target = "{target}"`)
	end
	return table.concat(lines, "\n") .. "\n"
end

return table.freeze(Helpers)
