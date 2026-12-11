--!strict
-- Styled output, prompts and reports for the CLI.

local richterm = require("@batteries/richterm")
local io = require("@lute/io")

local Ui = {}

local colorEnabled = true

local function paint(text: string, style: (string, boolean?) -> string): string
	return style(text, not colorEnabled)
end

--- Enable or disable ANSI colors (the `--no-color` flag, the `NO_COLOR` variable).
function Ui.setColor(enabled: boolean)
	colorEnabled = enabled
end

--- Whether colors are enabled.
function Ui.colorEnabled(): boolean
	return colorEnabled
end

--- The `[sherpa]` brand label.
function Ui.label(): string
	return paint("[sherpa]", richterm.cyan) .. " "
end

function Ui.info(message: string)
	print(Ui.label() .. message)
end

function Ui.ok(message: string)
	print(Ui.label() .. paint("✔ ", richterm.green) .. message)
end

function Ui.warn(message: string)
	print(Ui.label() .. paint("! ", richterm.yellow) .. message)
end

function Ui.error(message: string)
	print(Ui.label() .. paint("✖ ", richterm.red) .. message)
end

function Ui.detail(message: string)
	print(paint("  " .. message, richterm.gray))
end

function Ui.header(message: string)
	print()
	print(paint(message, richterm.bold))
end

function Ui.plain(message: string)
	print(message)
end

function Ui.newline()
	print("")
end

--- Ask a question and read a line. An empty string is a valid answer.
function Ui.question(prompt: string): string
	io.write(prompt)
	local answer = io.read()
	return (string.gsub(answer, "\r", ""))
end

--- Yes/no confirmation.
function Ui.confirm(prompt: string, defaultYes: boolean): boolean
	local hint = if defaultYes then "[Y/n]" else "[y/N]"
	local answer = string.lower(Ui.question(`{prompt} {hint}: `))

	if answer == "" then
		return defaultYes
	end
	if answer == "y" or answer == "yes" then
		return true
	end
	if answer == "n" or answer == "no" then
		return false
	end

	Ui.warn(`did not understand "{answer}", assuming {if defaultYes then "yes" else "no"}`)
	return defaultYes
end

--- Numbered choice without arrows: `1..n`, Enter keeps the default option.
function Ui.select(prompt: string, options: { string }, defaultIndex: number): number
	Ui.header(prompt)

	for index, option in options do
		local marker = if index == defaultIndex then paint("  (default)", richterm.dim) else ""
		print(`  {index}) {option}{marker}`)
	end

	local answer = Ui.question(`choice [{defaultIndex}]: `)
	if answer == "" then
		return defaultIndex
	end

	local parsed = tonumber(answer)
	if parsed == nil or parsed < 1 or parsed > #options then
		Ui.warn(`invalid choice "{answer}", using {defaultIndex}`)
		return defaultIndex
	end

	return math.floor(parsed)
end

export type ReportRow = {
	label: string,
	status: "pass" | "fail" | "skip" | "warn",
	detail: string?,
}

local statusLabel = {
	pass = function(text: string): string
		return paint(text, richterm.green)
	end,
	fail = function(text: string): string
		return paint(text, richterm.red)
	end,
	warn = function(text: string): string
		return paint(text, richterm.yellow)
	end,
	skip = function(text: string): string
		return paint(text, richterm.gray)
	end,
}

local statusTag = {
	pass = "[PASS]",
	fail = "[FAIL]",
	warn = "[WARN]",
	skip = "[SKIP]",
}

--- Print a summary table of statuses.
function Ui.report(rows: { ReportRow })
	for _, row in rows do
		local tag = statusTag[row.status]
		local line = `{statusLabel[row.status](tag)} {row.label}`
		if row.detail and row.detail ~= "" then
			line ..= paint(` — {row.detail}`, richterm.gray)
		end
		print(line)
	end
end

--- Print the duration of a step.
function Ui.ms(message: string, startedAt: number): string
	local elapsed = (os.clock() - startedAt) * 1000
	local rendered = string.format("%.0fms", elapsed)
	print(Ui.label() .. message .. paint(` ({rendered})`, richterm.gray))
	return rendered
end

return table.freeze(Ui)
