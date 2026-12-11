--!strict
-- Typed CLI errors with a return code.

export type ErrorKind = "config" | "usage" | "tool" | "io" | "internal"

export type CliError = {
	__sherpa: "error",
	kind: ErrorKind,
	code: number,
	message: string,
}

local Errors = {}

--- Create an error object.
function Errors.new(kind: ErrorKind, message: string, code: number?): CliError
	return {
		__sherpa = "error",
		kind = kind,
		code = code or 1,
		message = message,
	}
end

--- Check that a value is one of our errors.
function Errors.is(value: unknown): boolean
	if typeof(value) ~= "table" then
		return false
	end

	local candidate = value :: { [string]: unknown }
	return candidate.__sherpa == "error" and type(candidate.message) == "string"
end

--- Raise a typed error.
function Errors.raise(kind: ErrorKind, message: string, code: number?)
	error(Errors.new(kind, message, code), 0)
end

--- Turn anything into a (message, return code) pair.
function Errors.describe(value: unknown): (string, number)
	if Errors.is(value) then
		local cliError = value :: CliError
		return cliError.message, cliError.code
	end

	if typeof(value) == "table" then
		local candidate = value :: { [string]: unknown }
		if type(candidate.message) == "string" then
			return candidate.message :: string, 1
		end
	end

	return tostring(value), 1
end

--- Config read or validation error.
function Errors.config(message: string)
	Errors.raise("config", message, 1)
end

--- CLI usage error (bad flags, missing argument).
function Errors.usage(message: string)
	Errors.raise("usage", message, 2)
end

--- An external tool exited with an error.
function Errors.tool(name: string, detail: string)
	Errors.raise("tool", `{name}: {detail}`, 1)
end

--- Filesystem error.
function Errors.io(message: string)
	Errors.raise("io", message, 1)
end

return table.freeze(Errors)
