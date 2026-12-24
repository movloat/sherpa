-- JSON Schema generator for `sherpa.toml` (JSON Schema Draft-07).
--
-- The schema is deterministic: it is built from the same documented sections as the parser and
-- serialised with sorted keys, so `sherpa sync` only rewrites `.sherpa/sherpa.schema.json` when the
-- schema actually changes.

const jsonx = require("@utils/jsonx")

const Schema = {}

const DRAFT_07 = "http://json-schema.org/draft-07/schema#"

const function ref(name: string): { [string]: any }
	return { ["$ref"] = `#/definitions/{name}` }
end

const function objectSchema(properties: { [string]: any }, required: { string }?, additional: any?): { [string]: any }
	const result: { [string]: any } = { type = "object", properties = properties }
	if required ~= nil and #required > 0 then
		result.required = required
	end
	result.additionalProperties = if additional == nil then false else additional
	return result
end

const function stringArray(description: string): { [string]: any }
	return { type = "array", description = description, items = { type = "string" } }
end

const function stringMap(description: string, value: any): { [string]: any }
	return { type = "object", description = description, additionalProperties = value }
end

--- Build the schema document as a plain table.
function Schema.document(): { [string]: any }
	const scalar = {
		oneOf = {
			{ type = "string" },
			{ type = "number" },
			{ type = "boolean" },
		},
	}
	const toolSpec = {
		type = "string",
		pattern = "^[^@\\s]+@[^@\\s]+$",
		description = "Rokit tool specification with an exact version, for example owner/name@1.2.3",
	}
	const profileProperties: { [string]: any } = {
		minify = { type = "boolean", description = "Enable Darklua minification rules (Roblox only)" },
		inline_constants = {
			type = "boolean",
			description = "Enable Darklua constant-folding rules (Roblox only)",
		},
		sourcemap = {
			type = "boolean",
			description = "Refresh sourcemap.json at dev cold start (missing sourcemaps are always generated)",
		},
		define = {
			type = "object",
			description = "Global constants injected by Darklua; child profiles merge over the parent",
			additionalProperties = scalar,
		},
		output = { type = "string", description = "Output artifact path for sherpa build" },
	}
	const namedProfileProperties: { [string]: any } = {}
	for key, value in profileProperties do
		namedProfileProperties[key] = value
	end
	namedProfileProperties.inherits = {
		type = "string",
		description = "Base profile: prod (default), dev or another named profile",
	}

	const styluaOptions = objectSchema({
		column_width = { type = "number", description = "Line width (default 120)" },
		line_endings = { type = "string", description = "Line ending style (default Unix)" },
		indent_type = { type = "string", description = "Indentation type (default Tabs)" },
		indent_width = { type = "number", description = "Indentation width (default 4)" },
		quote_style = { type = "string", description = "Quote style (default AutoPreferDouble)" },
		call_parentheses = { type = "string", description = "Call parentheses style (default Always)" },
		collapse_simple_statement = {
			type = "string",
			description = "Collapse simple statements (default Never)",
		},
	}, nil, false)

	const darkluaOptions = objectSchema({
		extra_rules = {
			type = "array",
			description = "Darklua rules appended to every generated profile",
			items = {},
		},
	}, nil, false)

	const rojoOptions = objectSchema({
		port = { type = "number", description = "Port passed to rojo serve --port (default 34872)" },
	}, nil, false)

	const rocaleOptions = objectSchema({
		universe_id = { type = "integer", minimum = 1, description = "Roblox universe ID (required)" },
		place_id = { type = "integer", minimum = 1, description = "Roblox place ID (required)" },
		load_project = { type = "string", description = "Load a Rojo project file (--load.project)" },
		load_place = { type = "string", description = "Load a place file (--load.place)" },
		load_version = {
			type = "integer",
			minimum = 0,
			description = "Load a specific place version (--load.version)",
		},
		output = { type = "string", description = "Output path for --output" },
		timeout = { type = "number", exclusiveMinimum = 0, description = "Request timeout in seconds" },
		poll_interval = {
			type = "number",
			exclusiveMinimum = 0,
			description = "Poll interval in seconds",
		},
		lua_globals = {
			type = "object",
			description = "Lua globals passed as key=value pairs",
			additionalProperties = scalar,
		},
		binary_output = { type = "string", description = "Binary output path (--binaryOutput)" },
		verbose = { type = "boolean", description = "Pass --verbose to rocale-cli" },
	}, { "universe_id", "place_id" }, false)
	-- At most one of the three load options may be set.
	rocaleOptions.allOf = {
		{ ["not"] = { required = { "load_project", "load_place" } } },
		{ ["not"] = { required = { "load_project", "load_version" } } },
		{ ["not"] = { required = { "load_place", "load_version" } } },
	}

	const taskObject = objectSchema({
		cmd = { type = "string", pattern = "\\S", description = "Shell command line" },
		watch = stringArray("Globs that rerun the task inside sherpa dev"),
	}, { "cmd" }, false)

	const editor = objectSchema({
		type = {
			type = "string",
			enum = { "vscode", "zed", "neovim", "none" },
			description = "Target editor (default none)",
		},
		nesting = {
			type = "boolean",
			description = "Merge explorer.fileNesting and files.exclude rules (default true)",
		},
		extensions = {
			type = "boolean",
			description = "Generate .vscode/extensions.json recommendations (default true)",
		},
		tasks = { type = "boolean", description = "Generate .vscode/tasks.json (default true)" },
	}, nil, false)

	const check = objectSchema({
		strict = { type = "boolean", description = "Write languageMode = strict to .luaurc (default true)" },
		format = { type = "boolean", description = "Run stylua --check during sherpa check (default true)" },
		lute = {
			type = "boolean",
			description = "Run lute check and lute lint on the Lute runtime (default true)",
		},
	}, nil, false)

	const test = objectSchema({
		runner = {
			type = "string",
			enum = { "lune", "lute", "rocale" },
			description = "Test runner binary",
		},
		entrypoint = { type = "string", description = "Path to the test runner script" },
	}, { "runner", "entrypoint" }, false)

	const hooks = objectSchema({
		pre_build = stringArray("Tasks run before sherpa build and at sherpa dev cold start"),
		post_build = stringArray("Tasks run after sherpa build"),
		pre_check = stringArray("Tasks run before sherpa check"),
		pre_test = stringArray("Tasks run before sherpa test"),
	}, nil, false)

	const build = objectSchema({
		dev = objectSchema(profileProperties, nil, false),
		prod = objectSchema(profileProperties, nil, false),
		profiles = {
			type = "object",
			description = "Named build profiles; each inherits prod unless inherits is set",
			propertyNames = {
				pattern = "^[A-Za-z0-9_-]+$",
				["not"] = { enum = { "dev", "prod" } },
			},
			additionalProperties = objectSchema(namedProfileProperties, nil, false),
		},
	}, nil, false)

	const tools = {
		type = "object",
		description = "Rokit tool pins; legacy tool option tables are still accepted",
		properties = {
			stylua = { oneOf = { ref("toolSpec"), ref("styluaOptions") } },
			darklua = { oneOf = { ref("toolSpec"), ref("darkluaOptions") } },
			rojo = { oneOf = { ref("toolSpec"), ref("rojoOptions") } },
			rocale = { oneOf = { ref("toolSpec"), ref("rocaleOptions") } },
		},
		additionalProperties = ref("toolSpec"),
	}

	const dependencySpec = {
		type = "object",
		description = "pesde dependency specifier (name/version, wally, repo/rev, workspace or path)",
		minProperties = 1,
		additionalProperties = {},
	}
	const dependencyMap = stringMap("Package aliases mapped to dependency specifier tables", ref("dependencySpec"))

	const packages = {
		type = "object",
		description = "Declarative pesde dependencies; flat aliases are regular dependencies",
		properties = {
			dependencies = dependencyMap,
			dev_dependencies = dependencyMap,
			peer_dependencies = dependencyMap,
			indices = stringMap("pesde index names mapped to index URLs", { type = "string" }),
		},
		additionalProperties = ref("dependencySpec"),
	}

	const plugins = {
		type = "object",
		description = "Plugin-owned tables; sherpa preserves their contents without validation",
		additionalProperties = { type = "object" },
	}

	const project = objectSchema({
		name = {
			type = "string",
			minLength = 1,
			description = "Project name; trimmed, non-empty and free of control characters",
		},
		runtime = {
			type = "string",
			enum = { "roblox", "lune", "lute" },
			description = "Target Luau runtime and build pipeline",
		},
		target = {
			type = "string",
			enum = { "game", "plugin", "package", "general" },
			description = "Project shape (roblox: game/plugin/package; lune/lute: general/package)",
		},
		src = { type = "string", description = "Source directory relative to the project root (default src)" },
		entry = {
			type = "string",
			description = "Entrypoint path relative to the project root",
		},
	}, { "name", "runtime" }, false)

	const definitions = {
		project = project,
		editor = editor,
		buildProfile = objectSchema(profileProperties, nil, false),
		styluaOptions = styluaOptions,
		darkluaOptions = darkluaOptions,
		rojoOptions = rojoOptions,
		rocaleOptions = rocaleOptions,
		toolSpec = toolSpec,
		dependencySpec = dependencySpec,
	}

	return {
		["$schema"] = DRAFT_07,
		title = "sherpa.toml",
		description = "Configuration reference for a sherpa project",
		type = "object",
		required = { "project" },
		additionalProperties = false,
		properties = {
			project = ref("project"),
			aliases = stringMap("Short names mapped to project paths; leading @ is stripped", { type = "string" }),
			editor = ref("editor"),
			build = build,
			check = check,
			tasks = {
				type = "object",
				description = "Project shell tasks; a string shorthand or { cmd, watch }",
				properties = {},
				additionalProperties = {
					oneOf = {
						{ type = "string", pattern = "\\S", description = "Shell command line" },
						taskObject,
					},
				},
			},
			hooks = hooks,
			test = test,
			tools = tools,
			tool_options = objectSchema({
				stylua = ref("styluaOptions"),
				darklua = ref("darkluaOptions"),
				rojo = ref("rojoOptions"),
				rocale = ref("rocaleOptions"),
			}, nil, false),
			packages = packages,
			plugins = plugins,
		},
		definitions = definitions,
	}
end

--- The schema as pretty-printed JSON without a trailing newline.
function Schema.json(): string
	return jsonx.encodePretty(Schema.document())
end

--- The schema as a file payload with the conventional trailing newline.
function Schema.generate(): string
	return Schema.json() .. "\n"
end

return table.freeze(Schema)
