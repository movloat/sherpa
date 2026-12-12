--!strict
-- Styled output, prompts and reports for the CLI.
--
-- Everything printed here is ASCII on purpose. Windows consoles still default to an OEM
-- code page (437, 866, 1251, ...), and bytes written by the process are decoded with that
-- code page, so characters like U+2014 (em dash), U+2192 (arrow) or U+2714 (check mark)
-- come out as mojibake. ANSI colors are ASCII escape sequences, so they keep working.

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
	print(Ui.label() .. paint("+ ", richterm.green) .. message)
end

function Ui.warn(message: string)
	print(Ui.label() .. paint("! ", richterm.yellow) .. message)
end

function Ui.error(message: string)
	print(Ui.label() .. paint("x ", richterm.red) .. message)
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

--- Turn one raw answer into the value a prompt compares: drop the line ending and
--- surrounding whitespace. Lute hands back the terminator (`\r\n` on Windows), so
--- comparing the raw line never matched a plain "y".
function Ui.normalizeAnswer(raw: string): string
	local withoutEol = (string.gsub(raw, "[\r\n]+$", ""))
	return string.match(withoutEol, "^%s*(.-)%s*$") or ""
end

--- Split one stdin chunk into answers. A trailing newline is not an answer, so a typed
--- `y` and a piped `y\n` behave the same; with piped input the remaining lines are kept
--- for the following prompts.
function Ui.splitAnswers(raw: string): { string }
	local lines: { string } = {}
	local start = 1

	while true do
		local index = string.find(raw, "\n", start, true)
		if index == nil then
			table.insert(lines, string.sub(raw, start))
			break
		end
		table.insert(lines, string.sub(raw, start, index - 1))
		start = index + 1
	end

	if #lines > 0 and lines[#lines] == "" then
		table.remove(lines)
	end

	local answers: { string } = {}
	for _, line in lines do
		table.insert(answers, Ui.normalizeAnswer(line))
	end

	return answers
end

local pendingAnswers: { string } = {}

--- Ask a question and read an answer. An empty string is a valid answer.
function Ui.question(prompt: string): string
	io.write(prompt)

	if #pendingAnswers == 0 then
		local ok, raw = pcall(io.read)
		if not ok or type(raw) ~= "string" then
			return ""
		end
		for _, answer in Ui.splitAnswers(raw) do
			table.insert(pendingAnswers, answer)
		end
		if #pendingAnswers == 0 then
			return ""
		end
	end

	return table.remove(pendingAnswers, 1) or ""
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
			line ..= paint(` - {row.detail}`, richterm.gray)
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
