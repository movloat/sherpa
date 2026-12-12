--!strict
-- Shared sherpa types. No logic here, only data contracts.

--- Project runtime.
export type Runtime = "roblox" | "lune" | "lute"

--- Build target (see `core/config` for the allowed pairs).
export type Target = "game" | "plugin" | "package" | "general"

--- Supported editors.
export type EditorType = "vscode" | "zed" | "neovim" | "none"

--- Supported test runners.
export type TestRunner = "lune" | "lute" | "rocale"

--- Scalar TOML value.
export type TomlScalar = string | number | boolean

--- TOML value (what the `sherpa.toml` parser returns).
export type TomlValue = TomlScalar | { TomlValue } | { [string]: TomlValue }

--- `stylua` overrides from `[tools.stylua]`.
export type StyluaOptions = {
	column_width: number?,
	line_endings: string?,
	indent_type: string?,
	indent_width: number?,
	quote_style: string?,
	call_parentheses: string?,
	collapse_simple_statement: string?,
}

--- `darklua` overrides from `[tools.darklua]`.
export type DarkluaOptions = {
	extra_rules: { TomlValue }?,
}

--- `rojo` overrides from `[tools.rojo]`.
export type RojoOptions = {
	port: number?,
}

--- The whole `[tools.*]` section (escape hatches).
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
	--- Entrypoint for `sherpa run`/`dev`/`build` on the `lune` and `lute` runtimes.
	entry: string,
}

--- `[editor]`
export type EditorConfig = {
	type: EditorType,
	nesting: boolean,
	extensions: boolean,
	tasks: boolean,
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
	--- Run `lute check` and `lute lint` (only meaningful for the `lute` runtime).
	lute: boolean,
}

--- Normalised `sherpa.toml`.
export type SherpaConfig = {
	project: ProjectConfig,
	aliases: { [string]: string },
	editor: EditorConfig,
	build: BuildConfig,
	test: TestConfig?,
	check: CheckConfig,
	tools: ToolOverrides,
}

--- Project context: config plus the paths derived from it.
export type ProjectContext = {
	root: string,
	sherpaDir: string,
	distDir: string,
	distDevDir: string,
	sourcemapPath: string,
	buildProjectPath: string,
	devProjectPath: string,
	globalTypesPath: string,
	statePath: string,
	configPath: string,
	config: SherpaConfig,
	isWindows: boolean,
}

--- Result of running an external process.
export type RunResult = {
	ok: boolean,
	exitcode: number,
	stdout: string,
	stderr: string,
}

--- Step status in a `check`/`ci` report.
export type StepStatus = "pass" | "fail" | "skip"

--- Result of one pipeline step.
export type StepResult = {
	name: string,
	status: StepStatus,
	output: string,
}

--- `.sherpa/state.json` record.
export type StateData = {
	configHash: string,
	sherpaVersion: string,
	lastSync: number,
}

--- Build profile name.
export type BuildProfile = "dev" | "prod"

return table.freeze({})
