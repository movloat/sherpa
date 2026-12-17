-- `sherpa metadata [--format-version=1]`: print the normalized project state as JSON.

const args = require("@utils/args")
const context = require("@core/context")
const errors = require("@utils/errors")
const metadata = require("@core/metadata")

const Metadata = {}

function Metadata.run(parsed: args.ParsedArgs): number
	const formatVersion = args.value(parsed, "format-version") or "1"
	if formatVersion ~= "1" then
		errors.usage(`metadata: unsupported format version "{formatVersion}" (expected 1)`)
	end

	print(metadata.json(context.discover()))
	return 0
end

return table.freeze(Metadata)
