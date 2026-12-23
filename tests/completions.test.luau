const test = require("@std/test")

const completions = require("@core/completions")
const config = require("@core/config")
const helpers = require("@tests/helpers")

const COMMANDS = {
	"init",
	"sync",
	"dev",
	"build",
	"run",
	"task",
	"check",
	"test",
	"ci",
	"doctor",
	"hooks",
	"add",
	"install",
	"update",
	"remove",
	"metadata",
	"schema",
	"completions",
	"help",
}

const FLAGS = {
	"--version",
	"--help",
	"--no-color",
	"--preset",
	"--runtime",
	"--target",
	"--test",
	"--editor",
	"--name",
	"--yes",
	"--force",
	"--no-install",
	"--profile",
	"--dev",
	"--force-rojo",
	"--fix",
	"--format-version",
}

test.suite("completions", function(suite)
	suite:case("supports the four documented shells", function(assert)
		assert.eq(#completions.shells, 4)
		assert.eq(completions.script("unknown"), nil)
		for _, shell in completions.shells do
			const script = completions.script(shell)
			assert.eq(script ~= nil, true, `{shell} should have a script`)
			assert.eq(#(script :: string) > 500, true, `{shell} script should not be empty`)
		end
	end)

	suite:case("every script covers all commands and flags", function(assert)
		for _, shell in completions.shells do
			const script = completions.script(shell) :: string
			for _, command in COMMANDS do
				assert.strContains(script, command)
			end
			for _, flag in FLAGS do
				if shell == "fish" then
					assert.strContains(script, "-l " .. string.sub(flag, 3))
				else
					assert.strContains(script, flag)
				end
			end
			if shell == "fish" then
				assert.strContains(script, "--candidates=$argv[1]")
			elseif shell == "powershell" then
				assert.strContains(script, "Get-SherpaCandidates 'tasks'")
				assert.strContains(script, "Get-SherpaCandidates 'profiles'")
			else
				assert.strContains(script, "--candidates=tasks")
				assert.strContains(script, "--candidates=profiles")
			end
			assert.strContains(script, "pkg")
			assert.strContains(script, "tool")
			assert.strContains(script, "roblox-game")
		end
	end)

	suite:case("uses the shell's native registration mechanism", function(assert)
		assert.strContains(completions.script("bash") :: string, "complete -F _sherpa_complete sherpa")
		assert.strContains(completions.script("zsh") :: string, "#compdef sherpa")
		assert.strContains(completions.script("fish") :: string, "complete -c sherpa")
		assert.strContains(
			completions.script("powershell") :: string,
			"Register-ArgumentCompleter -Native -CommandName sherpa"
		)
	end)

	suite:case("serves sorted task and profile candidates", function(assert)
		const parsed = config.parse(helpers.minimalConfig("lute", nil) .. [[

[tasks]
zeta = "echo zeta"
alpha = "echo alpha"

[build.profiles.staging]
minify = false
]])

		const taskNames = completions.candidates(parsed, "tasks")
		assert.eq(table.concat(taskNames, ","), "alpha,zeta")

		const profiles = completions.candidates(parsed, "profiles")
		assert.eq(table.concat(profiles, ","), "dev,prod,staging")
		assert.eq(#completions.candidates(parsed, "unknown"), 0)
	end)
end)

return true
