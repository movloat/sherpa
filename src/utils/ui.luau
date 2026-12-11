--!strict
-- Стилизованный вывод, промпты и отчёты для CLI.

local richterm = require("@batteries/richterm")
local io = require("@lute/io")

local Ui = {}

local colorEnabled = true

local function paint(text: string, style: (string, boolean?) -> string): string
	return style(text, not colorEnabled)
end

--- Включить/выключить ANSI-цвета (флаг `--no-color`, переменная `NO_COLOR`).
function Ui.setColor(enabled: boolean)
	colorEnabled = enabled
end

--- Включены ли цвета.
function Ui.colorEnabled(): boolean
	return colorEnabled
end

--- Строка `[sherpa]` в стиле бренда.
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

--- Задать вопрос и прочитать строку. Пустая строка — валидный ответ.
function Ui.question(prompt: string): string
	io.write(prompt)
	local answer = io.read()
	return (string.gsub(answer, "\r", ""))
end

--- Подтверждение да/нет.
function Ui.confirm(prompt: string, defaultYes: boolean): boolean
	local hint = if defaultYes then "[Y/n]" else "[y/N]"
	local answer = string.lower(Ui.question(`{prompt} {hint}: `))

	if answer == "" then
		return defaultYes
	end
	if answer == "y" or answer == "yes" or answer == "д" or answer == "да" then
		return true
	end
	if answer == "n" or answer == "no" or answer == "н" or answer == "нет" then
		return false
	end

	Ui.warn(`Не понял ответ "{answer}", считаю {if defaultYes then "да" else "нет"}`)
	return defaultYes
end

--- Нумерованный выбор без стрелок: `1..n`, Enter — вариант по умолчанию.
function Ui.select(prompt: string, options: { string }, defaultIndex: number): number
	Ui.header(prompt)

	for index, option in options do
		local marker = if index == defaultIndex then paint("  (по умолчанию)", richterm.dim) else ""
		print(`  {index}) {option}{marker}`)
	end

	local answer = Ui.question(`Выбор [{defaultIndex}]: `)
	if answer == "" then
		return defaultIndex
	end

	local parsed = tonumber(answer)
	if parsed == nil or parsed < 1 or parsed > #options then
		Ui.warn(`Некорректный выбор "{answer}", беру {defaultIndex}`)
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

--- Напечатать сводную таблицу статусов.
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

--- Напечатать длительность шага.
function Ui.ms(message: string, startedAt: number): string
	local elapsed = (os.clock() - startedAt) * 1000
	local rendered = string.format("%.0fms", elapsed)
	print(Ui.label() .. message .. paint(` ({rendered})`, richterm.gray))
	return rendered
end

return table.freeze(Ui)
