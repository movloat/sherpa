--!strict
-- Thin wrapper over Git: init, identity, commit, hooks.

local path = require("@std/path")

local runner = require("@tools/runner")

local Git = {}

local function trim(value: string): string
	return string.match(value, "^%s*(.-)%s*$") or ""
end

--- Git is available in PATH.
function Git.available(): boolean
	return runner.which("git") ~= nil
end

--- Whether the directory is a Git repository.
function Git.isRepo(root: string): boolean
	local result = runner.run({ "git", "rev-parse", "--is-inside-work-tree" }, { cwd = root })
	return result.ok and trim(result.stdout) == "true"
end

--- `git init` in the project directory.
function Git.init(root: string)
	runner.mustRun({ "git", "init" }, { cwd = root }, "git init")
end

--- Whether `user.name` and `user.email` are configured.
function Git.identityConfigured(root: string): boolean
	local name = runner.run({ "git", "config", "user.name" }, { cwd = root })
	local email = runner.run({ "git", "config", "user.email" }, { cwd = root })

	if not name.ok or not email.ok then
		return false
	end

	return trim(name.stdout) ~= "" and trim(email.stdout) ~= ""
end

--- `git add -A`.
function Git.addAll(root: string)
	runner.mustRun({ "git", "add", "-A" }, { cwd = root }, "git add")
end

--- `git commit -m <message>`.
function Git.commit(root: string, message: string)
	runner.mustRun({ "git", "commit", "-m", message, "--no-gpg-sign" }, { cwd = root }, "git commit")
end

--- Hooks directory (absolute path) or `nil` if this is not a repository.
function Git.hooksDir(root: string): string?
	local result = runner.run({ "git", "rev-parse", "--git-path", "hooks" }, { cwd = root })
	if not result.ok then
		return nil
	end

	local relative = trim(result.stdout)
	if relative == "" then
		return nil
	end

	if path.isAbsolute(relative) then
		return relative
	end

	return path.format(path.join(root, relative))
end

return table.freeze(Git)
