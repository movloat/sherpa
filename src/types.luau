--!strict
-- Общие типы sherpa. Никакой логики, только контракты данных.

--- Рантайм проекта.
export type Runtime = "roblox" | "lune" | "lute"

--- Таргет сборки (допустимые пары смотри в `core/config`).
export type Target = "game" | "plugin" | "package" | "general"

--- Поддерживаемые редакторы.
export type EditorType = "vscode" | "zed" | "neovim" | "none"

--- Поддерживаемые раннеры тестов.
export type TestRunner = "lune" | "lute" | "rocale"

--- Скалярное значение TOML.
export type TomlScalar = string | number | boolean

--- Значение TOML (то, что возвращает парсер `sherpa.toml`).
export type TomlValue = TomlScalar | { TomlValue } | { [string]: TomlValue }

--- Переопределения `stylua` из `[tools.stylua]`.
export type StyluaOptions = {
	column_width: number?,
	line_endings: string?,
	indent_type: string?,
	indent_width: number?,
	quote_style: string?,
	call_parentheses: string?,
	collapse_simple_statement: string?,
}

--- Переопределения `darklua` из `[tools.darklua]`.
export type DarkluaOptions = {
	extra_rules: { TomlValue }?,
}

--- Переопределения `rojo` из `[tools.rojo]`.
export type RojoOptions = {
	port: number?,
}

--- Секция `[tools.*]` целиком (escape hatches).
export type ToolOverrides = {
	stylua: StyluaOptions?,
	darklua: DarkluaOptions?,
	rojo: RojoOptions?,
}

--- `[project]`
export type ProjectConfig = {
	name: string,
	runtime: Runtime,
	target: Target,
	src: string,
}

--- `[editor]`
export type EditorConfig = {
	type: EditorType,
	nesting: boolean,
}

--- `[build.dev]`
export type BuildDevConfig = {
	sourcemap: boolean,
}

--- `[build.prod]`
export type BuildProdConfig = {
	minify: boolean,
	inline_constants: boolean,
	define: { [string]: TomlScalar },
	output: string?,
}

--- `[build]`
export type BuildConfig = {
	dev: BuildDevConfig,
	prod: BuildProdConfig,
}

--- `[test]`
export type TestConfig = {
	runner: TestRunner,
	entrypoint: string,
}

--- `[check]`
export type CheckConfig = {
	strict: boolean,
	format: boolean,
}

--- Нормализованный `sherpa.toml`.
export type SherpaConfig = {
	project: ProjectConfig,
	aliases: { [string]: string },
	editor: EditorConfig,
	build: BuildConfig,
	test: TestConfig?,
	check: CheckConfig,
	tools: ToolOverrides,
}

--- Контекст проекта: конфиг + вычисленные пути.
export type ProjectContext = {
	root: string,
	sherpaDir: string,
	distDir: string,
	sourcemapPath: string,
	buildProjectPath: string,
	globalTypesPath: string,
	statePath: string,
	configPath: string,
	config: SherpaConfig,
	isWindows: boolean,
}

--- Результат запуска внешнего процесса.
export type RunResult = {
	ok: boolean,
	exitcode: number,
	stdout: string,
	stderr: string,
}

--- Статус шага в отчёте `check`/`ci`.
export type StepStatus = "pass" | "fail" | "skip"

--- Результат шага пайплайна.
export type StepResult = {
	name: string,
	status: StepStatus,
	output: string,
}

--- Запись `.sherpa/state.json`.
export type StateData = {
	configHash: string,
	sherpaVersion: string,
	lastSync: number,
}

--- Описание профиля сборки.
export type BuildProfile = "dev" | "prod"

return table.freeze({})
