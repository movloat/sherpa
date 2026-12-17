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

--- `[tools.rocale]`: Open Cloud settings used by `sherpa test` when `[test].runner = "rocale"`.
export type RocaleOptions = {
	universe_id: number?,
	place_id: number?,
	load_project: string?,
	load_place: string?,
	load_version: number?,
	output: string?,
	timeout: number?,
	poll_interval: number?,
	lua_globals: { [string]: TomlScalar }?,
	binary_output: string?,
	verbose: boolean?,
}

--- The whole `[tools.*]` section (escape hatches).
export type ToolOverrides = {
	stylua: StyluaOptions?,
	darklua: DarkluaOptions?,
	rojo: RojoOptions?,
	rocale: RocaleOptions?,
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

--- `[build.dev]`, `[build.prod]` and `[build.profiles.<name>]` all normalize to this shape.
export type BuildProfileConfig = {
	minify: boolean,
	inline_constants: boolean,
	sourcemap: boolean,
	define: { [string]: TomlScalar },
	output: string?,
}

--- `[build.dev]`
export type BuildDevConfig = BuildProfileConfig

--- `[build.prod]`
export type BuildProdConfig = BuildProfileConfig

--- `[build.profiles.<name>]`, already resolved against its `inherits` base.
export type BuildProfilesConfig = { [string]: BuildProfileConfig }

--- `[build]`
export type BuildConfig = {
	dev: BuildDevConfig,
	prod: BuildProdConfig,
	--- Named profiles only; `dev` and `prod` stay in their own fields.
	profiles: BuildProfilesConfig,
}

--- One `[tasks]` entry: a command line, plus the globs that make `sherpa dev` rerun it.
export type TaskConfig = {
	cmd: string,
	watch: { string },
}

--- `[tasks]`
export type TasksConfig = { [string]: TaskConfig }

--- `[hooks]`: task names per lifecycle point.
export type HooksConfig = {
	pre_build: { string },
	post_build: { string },
	pre_check: { string },
	pre_test: { string },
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

--- One raw `[plugins.<name>]` table. Its schema belongs to the plugin.
export type PluginConfig = { [string]: TomlValue }

--- `[plugins]`: plugin-specific configuration preserved for external subcommands.
export type PluginsConfig = { [string]: PluginConfig }

--- Normalised `sherpa.toml`.
export type SherpaConfig = {
	project: ProjectConfig,
	aliases: { [string]: string },
	editor: EditorConfig,
	build: BuildConfig,
	tasks: TasksConfig,
	hooks: HooksConfig,
	test: TestConfig?,
	check: CheckConfig,
	tools: ToolOverrides,
	plugins: PluginsConfig,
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

--- Build profile name: `dev`, `prod`, or one from `[build.profiles.<name>]`.
export type BuildProfile = string

return table.freeze({})
