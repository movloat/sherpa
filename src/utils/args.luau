--!strict
-- Command-line argument parsing: subcommand, positional arguments and flags.

export type ParsedArgs = {
	command: string?,
	positionals: { string },
	flags: { [string]: string },
	passthrough: { string },
}

local Args = {}

--- Flags that take a value. `--flag value` is accepted as well as `--flag=value`, so
--- `sherpa init --runtime lute` no longer reads `lute` as a directory name.
Args.valueFlags = {
	name = true,
	runtime = true,
	target = true,
	editor = true,
	preset = true,
	test = true,
	profile = true,
} :: { [string]: boolean }

--- Whether a flag name expects a value.
function Args.takesValue(name: string): boolean
	return Args.valueFlags[name] == true
end

local function isFlag(token: string): boolean
	return string.sub(token, 1, 1) == "-" and #token > 1
end

--- Parse `process.args`.
---
--- Supported: `--name`, `--name=value`, `--name value` (for the flags in `Args.valueFlags`),
--- `-x`, `--` (everything after it goes verbatim into `passthrough`).
function Args.parse(argv: { string }): ParsedArgs
	local parsed: ParsedArgs = {
		command = nil,
		positionals = {},
		flags = {},
		passthrough = {},
	}

	local index = 1
	while index <= #argv do
		local token = argv[index]

		if token == "--" then
			for rest = index + 1, #argv do
				table.insert(parsed.passthrough, argv[rest])
			end
			break
		end

		if string.sub(token, 1, 2) == "--" then
			local body = string.sub(token, 3)
			local equals = string.find(body, "=", 1, true)
			if equals then
				parsed.flags[string.sub(body, 1, equals - 1)] = string.sub(body, equals + 1)
			else
				local nextToken = argv[index + 1]
				if Args.takesValue(body) and nextToken ~= nil and not isFlag(nextToken) then
					parsed.flags[body] = nextToken
					index += 1
				else
					parsed.flags[body] = "true"
				end
			end
		elseif string.sub(token, 1, 1) == "-" and #token > 1 then
			parsed.flags[string.sub(token, 2)] = "true"
		elseif parsed.command == nil then
			parsed.command = token
		else
			table.insert(parsed.positionals, token)
		end

		index += 1
	end

	return parsed
end

--- The flag is present (including with the value `false`).
function Args.has(parsed: ParsedArgs, name: string): boolean
	return parsed.flags[name] ~= nil
end

--- The flag is on (`--name` or `--name=true`).
function Args.isTrue(parsed: ParsedArgs, name: string): boolean
	local value = parsed.flags[name]
	if value == nil then
		return false
	end
	local lowered = string.lower(value)
	return lowered == "true" or lowered == "1" or lowered == "yes"
end

--- The flag's string value, if it is not a switch.
function Args.value(parsed: ParsedArgs, name: string): string?
	local value = parsed.flags[name]
	if value == nil or value == "true" then
		return nil
	end
	return value
end

--- The flag's numeric value.
function Args.number(parsed: ParsedArgs, name: string): number?
	local value = Args.value(parsed, name)
	if value == nil then
		return nil
	end
	return tonumber(value)
end

return table.freeze(Args)
