const path = require("@std/path")
const test = require("@std/test")

const completions = require("@core/completions")
const completionsInstall = require("@core/completions_install")
const fsExtra = require("@utils/fs_extra")
const helpers = require("@tests/helpers")

const function countOccurrences(text: string, needle: string): number
	local count = 0
	local start = 1
	while true do
		const found = string.find(text, needle, start, true)
		if found == nil then
			return count
		end
		count += 1
		start = found + #needle
	end
end

test.suite("completions install", function(suite)
	suite:case("detects the parent shell before the inherited SHELL variable", function(assert)
		assert.eq(completionsInstall.detectIn({ SHELL = "/bin/zsh" }, "pwsh.exe"), "powershell")
		assert.eq(completionsInstall.detectIn({ SHELL = "/bin/zsh" }, "bash.exe"), "bash")
		assert.eq(completionsInstall.detectIn({ SHELL = "/usr/bin/fish" }, nil), "fish")
		assert.eq(completionsInstall.detectIn({ SHELL = "/bin/bash" }, "cmd.exe"), nil)
		assert.eq(completionsInstall.detectIn({ SHELL = "C:\\Program Files\\Git\\bin\\bash.exe" }, nil), "bash")
		assert.eq(completionsInstall.shellFromName("-zsh"), "zsh")
		assert.eq(completionsInstall.label("powershell"), "PowerShell")
	end)

	suite:case("walks through a Rokit-style shim to the real shell", function(assert)
		const self = "C:\\Tools\\sherpa\\1.3.0\\sherpa.exe"

		assert.eq(completionsInstall.detectFromAncestors({}, { "sherpa.exe", "pwsh.exe" }, self), "powershell")
		assert.eq(
			completionsInstall.detectFromAncestors(
				{ SHELL = "/bin/zsh" },
				{ "sherpa.exe", "bash.exe", "WindowsTerminal.exe" },
				self
			),
			"bash"
		)
		-- An unsupported interactive shell in the chain must not fall back to the inherited shell.
		assert.eq(
			completionsInstall.detectFromAncestors(
				{ SHELL = "/bin/zsh" },
				{ "sherpa.exe", "cmd.exe", "pwsh.exe" },
				self
			),
			nil
		)
		-- A lone shim still falls back to SHELL.
		assert.eq(completionsInstall.detectFromAncestors({ SHELL = "/bin/zsh" }, { "sherpa.exe" }, self), "zsh")
	end)

	suite:case("installs bash completions and keeps the profile idempotent", function(assert)
		const home = helpers.sandbox("completions-install-bash")
		const profile = path.format(path.join(home, ".bashrc"))
		const scriptPath = path.format(path.join(home, "config", "sherpa", "completions", "sherpa.bash"))
		fsExtra.writeFile(profile, "export KEEP_ME=1\n")

		const options: completionsInstall.InstallOptions = {
			home = home,
			env = { XDG_CONFIG_HOME = path.format(path.join(home, "config")) },
			profilePath = profile,
		}
		const first = completionsInstall.install("bash", options)

		assert.eq(first.changed, true)
		assert.eq(first.scriptPath, scriptPath)
		assert.eq(first.profilePath, profile)
		assert.eq(fsExtra.readFile(scriptPath), (completions.script("bash") :: string) .. "\n")

		const profileText = fsExtra.readFile(profile) or ""
		assert.strContains(profileText, "export KEEP_ME=1")
		assert.strContains(profileText, "# >>> sherpa completions >>>")
		assert.strContains(profileText, `source '{fsExtra.toPosixPath(scriptPath)}'`)
		assert.eq(countOccurrences(profileText, "# >>> sherpa completions >>>"), 1)

		const second = completionsInstall.install("bash", options)
		assert.eq(second.changed, false)
		assert.eq(fsExtra.readFile(profile), profileText)
		helpers.cleanup(home)
	end)

	suite:case("replaces a managed block without touching surrounding comments", function(assert)
		const home = helpers.sandbox("completions-install-replace")
		const profile = path.format(path.join(home, ".bashrc"))
		fsExtra.writeFile(
			profile,
			"# before\n# >>> sherpa completions >>>\nsource '/old/sherpa.bash'\n# <<< sherpa completions <<<\n# after\n"
		)

		completionsInstall.install("bash", {
			home = home,
			env = { XDG_CONFIG_HOME = path.format(path.join(home, "config")) },
			profilePath = profile,
		})

		const profileText = fsExtra.readFile(profile) or ""
		assert.strContains(profileText, "# before")
		assert.strContains(profileText, "# after")
		assert.eq(string.find(profileText, "/old/sherpa.bash", 1, true), nil)
		assert.eq(countOccurrences(profileText, "# >>> sherpa completions >>>"), 1)
		assert.eq(countOccurrences(profileText, "# <<< sherpa completions <<<"), 1)
		helpers.cleanup(home)
	end)

	suite:case("installs fish completions into fish's auto-loaded directory", function(assert)
		const home = helpers.sandbox("completions-install-fish")
		const configHome = path.format(path.join(home, "config"))
		const scriptPath = path.format(path.join(configHome, "fish", "completions", "sherpa.fish"))
		const options: completionsInstall.InstallOptions = {
			home = home,
			env = { XDG_CONFIG_HOME = configHome },
		}

		const first = completionsInstall.install("fish", options)
		assert.eq(first.changed, true)
		assert.eq(first.profilePath, nil)
		assert.eq(first.scriptPath, scriptPath)
		assert.eq(fsExtra.readFile(scriptPath), (completions.script("fish") :: string) .. "\n")

		const second = completionsInstall.install("fish", options)
		assert.eq(second.changed, false)
		helpers.cleanup(home)
	end)

	suite:case("writes the PowerShell loader into the requested profile", function(assert)
		const home = helpers.sandbox("completions-install-powershell")
		const profile = path.format(path.join(home, "Microsoft.PowerShell_profile.ps1"))
		const scriptPath = path.format(path.join(home, ".config", "sherpa", "completions", "sherpa.ps1"))
		const options: completionsInstall.InstallOptions = {
			home = home,
			env = {},
			profilePath = profile,
		}

		completionsInstall.install("powershell", options)

		assert.eq(fsExtra.readFile(scriptPath), (completions.script("powershell") :: string) .. "\n")
		const profileText = fsExtra.readFile(profile) or ""
		assert.strContains(profileText, `. '{scriptPath}'`)
		assert.eq(countOccurrences(profileText, "# >>> sherpa completions >>>"), 1)
		helpers.cleanup(home)
	end)

	suite:case("escapes single quotes for both POSIX and PowerShell loaders", function(assert)
		const root = helpers.sandbox("completions-install-quoting")
		const home = path.format(path.join(root, "user's-home"))
		const bashProfile = path.format(path.join(home, ".bashrc"))
		const powershellProfile = path.format(path.join(home, "profile.ps1"))

		completionsInstall.install("bash", {
			home = home,
			env = { XDG_CONFIG_HOME = path.format(path.join(home, "config")) },
			profilePath = bashProfile,
		})
		const bashText = fsExtra.readFile(bashProfile) or ""
		assert.strContains(bashText, "user'\\''s-home")

		completionsInstall.install("powershell", {
			home = home,
			env = {},
			profilePath = powershellProfile,
		})
		const powershellText = fsExtra.readFile(powershellProfile) or ""
		assert.strContains(powershellText, "user''s-home")
		helpers.cleanup(root)
	end)

	suite:case("uses ZDOTDIR and existing bash startup files", function(assert)
		const home = helpers.sandbox("completions-install-profiles")
		const zdotdir = path.format(path.join(home, "zsh"))
		const bashProfile = path.format(path.join(home, ".bash_profile"))
		fsExtra.writeFile(bashProfile, "")

		assert.eq(
			completionsInstall.profilePath("zsh", home, { ZDOTDIR = zdotdir }),
			path.format(path.join(zdotdir, ".zshrc"))
		)
		assert.eq(completionsInstall.profilePath("bash", home, {}), bashProfile)
		assert.eq(completionsInstall.profilePath("fish", home, {}), nil)
		helpers.cleanup(home)
	end)
end)

return true
