-- `sherpa completions <shell>`: print a completion script.
-- Also hosts the lightweight `--candidates=tasks|profiles` helper used by the scripts.

const args = require("@utils/args")
const context = require("@core/context")
const completions = require("@core/completions")
const errors = require("@utils/errors")
const types = require("@src/types")

const CompletionsCommand = {}

const function printCandidates(kind: string): number
	const root = context.findRoot()
	if root == nil then
		return 0
	end

	const ok, ctx = pcall(context.create, root)
	if not ok then
		return 0
	end

	for _, name in completions.candidates((ctx :: types.ProjectContext).config, kind) do
		print(name)
	end
	return 0
end

function CompletionsCommand.run(parsed: args.ParsedArgs): number
	const kind = args.value(parsed, "candidates")
	if kind ~= nil then
		if kind ~= "tasks" and kind ~= "profiles" then
			errors.usage(`completions: unknown candidate kind "{kind}" (expected tasks or profiles)`)
		end
		return printCandidates(kind :: string)
	end

	const shell = parsed.positionals[1]
	if shell == nil or shell == "" then
		errors.usage("completions: missing shell (expected bash, zsh, fish or powershell)")
	end

	const script = completions.script(shell :: string)
	if script == nil then
		errors.usage(`completions: unknown shell "{shell}" (expected bash, zsh, fish or powershell)`)
	end

	print((string.gsub(script :: string, "\n$", "")))
	return 0
end

return table.freeze(CompletionsCommand)
