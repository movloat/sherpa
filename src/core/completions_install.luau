-- Install shell completions for the current user.
--
-- The scripts themselves live in `core/completions.luau`. This module decides which shell the
-- user is running, writes the script to a user-level config directory, and adds one idempotent
-- source block to the shell profile where the shell does not load completions by itself.

const path = require("@std/path")
const platform = require("@std/system/platform")
const process = require("@lute/process")

const completions = require("@core/completions")
const fsExtra = require("@utils/fs_extra")
const runner = require("@tools/runner")

const CompletionsInstall = {}

export type Environment = { [string]: string }

export type InstallOptions = {
	home: string?,
	env: Environment?,
	profilePath: string?,
}

export type InstallResult = {
	shell: string,
	scriptPath: string,
	profilePath: string?,
	changed: boolean,
}

const MARKER_START = "# >>> sherpa completions >>>"
const MARKER_END = "# <<< sherpa completions <<<"
const MARKER_NOTE = "# Added by `sherpa init`; remove this block to uninstall."

const UNSUPPORTED_SHELLS: { [string]: boolean } = {
	ash = true,
	cmd = true,
	csh = true,
	dash = true,
	ksh = true,
	sh = true,
	tcsh = true,
}

const function trim(value: string): string
	return string.match(value, "^%s*(.-)%s*$") or ""
end

const function envValue(env: Environment, name: string): string?
	const value = env[name]
	if value == nil or value == "" then
		return nil
	end
	return value
end

const function lastComponent(value: string): string
	return string.match(value, "[^/\\]+$") or value
end

--- Normalize a process or path name (`C:\...\pwsh.exe` -> `pwsh`).
const function processName(value: string?): string?
	if value == nil then
		return nil
	end

	local name = string.lower(lastComponent(trim(value :: string)))
	name = (string.gsub(name, "%.exe$", ""))
	name = (string.gsub(name, "^%-", ""))
	return if name == "" then nil else name
end

--- Map a process name to one of the shells `sherpa completions` supports.
function CompletionsInstall.shellFromName(value: string?): string?
	const name = processName(value)
	if name == "bash" then
		return "bash"
	elseif name == "zsh" then
		return "zsh"
	elseif name == "fish" then
		return "fish"
	elseif name == "pwsh" or name == "powershell" or name == "powershell_ise" then
		return "powershell"
	end
	return nil
end

--- Human-readable shell name for prompts and status output.
function CompletionsInstall.label(shell: string): string
	if shell == "powershell" then
		return "PowerShell"
	end
	return shell
end

const function unsupportedShell(value: string?): boolean
	const name = processName(value)
	return name ~= nil and UNSUPPORTED_SHELLS[name] == true
end

const function firstNonEmptyLine(value: string): string?
	for line in string.gmatch(value, "[^\r\n]+") do
		const trimmed = trim(line)
		if trimmed ~= "" then
			return trimmed
		end
	end
	return nil
end

--- Find the interpreter for the short PowerShell process-tree probe.
const function powerShellProbe(): string?
	const found = runner.which("pwsh") or runner.which("powershell")
	if found then
		return found
	end

	const systemRoot = envValue(process.env, "SystemRoot") or envValue(process.env, "windir")
	if systemRoot == nil then
		return nil
	end
	const bundled =
		path.format(path.join(systemRoot :: string, "System32", "WindowsPowerShell", "v1.0", "powershell.exe"))
	return if fsExtra.isFile(bundled) then bundled else nil
end

--- Names of the processes that launched sherpa, nearest first.
---
--- Rokit installs a generic shim in `~/.rokit/bin` that starts the real tool as a child with the
--- same executable name. Stopping at the immediate parent would therefore see `sherpa.exe`
--- instead of the user's shell, so walk up the tree until a shell (or the probe limit).
const function parentProcessNames(): { string }
	const names: { string } = {}
	const pid = process.pid()

	if platform.win32 then
		local program = powerShellProbe()
		if program == nil then
			return names
		end

		const script = [==[$p = Get-CimInstance Win32_Process -Filter 'ProcessId = ]==]
			.. tostring(pid)
			.. [==['
for ($i = 0; $i -lt 8 -and $p; $i++) {
    $parentId = $p.ParentProcessId
    if (-not $parentId -or $parentId -eq $p.ProcessId) { break }
    $p = Get-CimInstance Win32_Process -Filter ('ProcessId = ' + $parentId)
    if (-not $p) { break }
    $p.Name
    $name = $p.Name.ToLowerInvariant() -replace '\.exe$', ''
    if (@('pwsh', 'powershell', 'powershell_ise', 'bash', 'zsh', 'fish', 'cmd', 'sh', 'dash') -contains $name) {
        break
    }
}
]==]
		const result = runner.run({ program, "-NoLogo", "-NoProfile", "-NonInteractive", "-Command", script })
		if not result.ok then
			return names
		end
		for line in string.gmatch(result.stdout, "[^\r\n]+") do
			const name = trim(line)
			if name ~= "" then
				table.insert(names, name)
			end
		end
		return names
	end

	local current = tostring(pid)
	for _ = 1, 8 do
		const ppidResult = runner.run({ "ps", "-o", "ppid=", "-p", current })
		if not ppidResult.ok then
			break
		end
		const parentPid = firstNonEmptyLine(ppidResult.stdout)
		if parentPid == nil or parentPid == "0" or parentPid == "1" or parentPid == current then
			break
		end

		const nameResult = runner.run({ "ps", "-o", "comm=", "-p", parentPid :: string })
		if not nameResult.ok then
			break
		end
		const name = firstNonEmptyLine(nameResult.stdout)
		if name == nil then
			break
		end

		table.insert(names, name)
		if CompletionsInstall.shellFromName(name) ~= nil or unsupportedShell(name) then
			break
		end
		current = parentPid :: string
	end
	return names
end

--- First shell process in an ancestor chain, skipping launchers named like the tool itself.
const function firstShellProcess(ancestors: { string }, selfName: string?): string?
	const ownName = processName(selfName)
	for _, ancestor in ancestors do
		const name = processName(ancestor)
		if ownName ~= nil and name == ownName then
			continue
		end
		if CompletionsInstall.shellFromName(ancestor) ~= nil or unsupportedShell(ancestor) then
			return ancestor
		end
	end
	return nil
end

--- Detect a shell from an explicit ancestor chain and environment values. The parent chain wins:
--- it is the actual shell the user typed the command in, while `$SHELL` can be inherited from a
--- different login shell. A shell found in the chain blocks the fallback even when it is unsupported.
function CompletionsInstall.detectFromAncestors(env: Environment, ancestors: { string }, selfName: string?): string?
	const shellProcess = firstShellProcess(ancestors, selfName)
	if shellProcess then
		return CompletionsInstall.shellFromName(shellProcess)
	end
	return CompletionsInstall.shellFromName(envValue(env, "SHELL"))
end

--- Detect a shell from a single parent value (convenience for tests and one-level callers).
function CompletionsInstall.detectIn(env: Environment, parentName: string?): string?
	const ancestors: { string } = {}
	if parentName then
		table.insert(ancestors, parentName)
	end
	return CompletionsInstall.detectFromAncestors(env, ancestors, nil)
end

--- Detect the shell currently driving this process.
function CompletionsInstall.detect(): string?
	return CompletionsInstall.detectFromAncestors(process.env, parentProcessNames(), process.execPath())
end

const function configHome(home: string, env: Environment): string
	return envValue(env, "XDG_CONFIG_HOME") or path.format(path.join(home, ".config"))
end

--- User-level path of the generated completion script.
function CompletionsInstall.scriptPath(shell: string, home: string, env: Environment?): string
	const values: Environment = env or process.env
	const config = configHome(home, values)

	if shell == "fish" then
		-- Fish loads files from this directory automatically.
		return path.format(path.join(config, "fish", "completions", "sherpa.fish"))
	end

	const extension = if shell == "powershell" then "ps1" else shell
	return path.format(path.join(config, "sherpa", "completions", `sherpa.{extension}`))
end

const function firstExisting(home: string, candidates: { string }): string?
	for _, name in candidates do
		const target = path.format(path.join(home, name))
		if fsExtra.isFile(target) then
			return target
		end
	end
	return nil
end

const function bashProfile(home: string): string
	return firstExisting(home, { ".bashrc", ".bash_profile", ".bash_login", ".profile" })
		or path.format(path.join(home, ".bashrc"))
end

const function powerShellExecutable(shellProcess: string?, env: Environment): string?
	const names = if processName(shellProcess) == "powershell"
		then { "powershell", "pwsh" }
		else { "pwsh", "powershell" }

	for _, name in names do
		const found = runner.which(name)
		if found then
			return found
		end
	end

	const envShell = envValue(env, "SHELL")
	if CompletionsInstall.shellFromName(envShell) == "powershell" then
		return envShell
	end
	return nil
end

const function queryPowerShellProfile(program: string): string?
	const result = runner.run({ program, "-NoLogo", "-NoProfile", "-NonInteractive", "-Command", "$PROFILE" })
	if not result.ok then
		return nil
	end
	return firstNonEmptyLine(result.stdout)
end

const function powerShellProfile(home: string, env: Environment): string
	const ancestors = parentProcessNames()
	const shellProcess = firstShellProcess(ancestors, process.execPath()) or envValue(env, "SHELL")
	const program = powerShellExecutable(shellProcess, env)
	if program then
		const queried = queryPowerShellProfile(program)
		if queried and path.isAbsolute(queried) then
			return queried
		end
	end

	if processName(shellProcess) == "powershell" then
		return path.format(path.join(home, "Documents", "WindowsPowerShell", "Microsoft.PowerShell_profile.ps1"))
	end
	if platform.win32 then
		return path.format(path.join(home, "Documents", "PowerShell", "Microsoft.PowerShell_profile.ps1"))
	end
	return path.format(path.join(configHome(home, env), "powershell", "Microsoft.PowerShell_profile.ps1"))
end

--- Profile file that needs the loader block, or `nil` when the shell discovers the script by itself.
function CompletionsInstall.profilePath(shell: string, home: string, env: Environment?): string?
	const values: Environment = env or process.env

	if shell == "bash" then
		return bashProfile(home)
	elseif shell == "zsh" then
		const zdotdir = envValue(values, "ZDOTDIR") or home
		return path.format(path.join(zdotdir, ".zshrc"))
	elseif shell == "powershell" then
		return powerShellProfile(home, values)
	end

	return nil
end

const function singleQuote(value: string): string
	return "'" .. (string.gsub(value, "'", "'\\''")) .. "'"
end

const function powerShellSingleQuote(value: string): string
	return "'" .. (string.gsub(value, "'", "''")) .. "'"
end

const function loaderLine(shell: string, scriptPath: string): string
	if shell == "powershell" then
		return `. {powerShellSingleQuote(scriptPath)}`
	end
	return `source {singleQuote(fsExtra.toPosixPath(scriptPath))}`
end

const function loaderBlock(shell: string, scriptPath: string): string
	return table.concat({ MARKER_START, MARKER_NOTE, loaderLine(shell, scriptPath), MARKER_END }, "\n")
end

--- Replace an existing managed block instead of appending a duplicate.
const function upsertBlock(existing: string, block: string): string
	const startIndex = string.find(existing, MARKER_START, 1, true)
	if startIndex then
		const endIndex = string.find(existing, MARKER_END, startIndex, true)
		if endIndex then
			const after = string.sub(existing, endIndex + #MARKER_END)
			return string.sub(existing, 1, startIndex - 1) .. block .. after
		end
		-- A half-written block is safer to replace than to append next to.
		return string.sub(existing, 1, startIndex - 1) .. block .. "\n"
	end

	if existing ~= "" then
		const separator = if string.match(existing, "\n$") then "\n" else "\n\n"
		return existing .. separator .. block .. "\n"
	end
	return block .. "\n"
end

--- Write the completion script and, when needed, its loader in the shell profile.
function CompletionsInstall.install(shell: string, options: InstallOptions?): InstallResult
	const script = completions.script(shell)
	if script == nil then
		error(`unsupported shell "{shell}"`, 0)
	end

	const opts: InstallOptions = options or {}
	const env: Environment = opts.env or process.env
	const home = opts.home or process.homedir()
	const scriptPath = CompletionsInstall.scriptPath(shell, home, env)

	local changed = fsExtra.writeIfChanged(scriptPath, (script :: string) .. "\n")

	local profilePath: string? = nil
	if shell ~= "fish" then
		profilePath = opts.profilePath or CompletionsInstall.profilePath(shell, home, env)
	end

	if profilePath ~= nil then
		const target = profilePath :: string
		const existing = fsExtra.readFile(target) or ""
		const updated = upsertBlock(existing, loaderBlock(shell, scriptPath))
		if fsExtra.writeIfChanged(target, updated) then
			changed = true
		end
	end

	return {
		shell = shell,
		scriptPath = scriptPath,
		profilePath = profilePath,
		changed = changed,
	}
end

return table.freeze(CompletionsInstall)
