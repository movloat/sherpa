-- Shell completion scripts for `sherpa completions <shell>`.
--
-- The scripts are self-contained and call the lightweight
-- `sherpa completions --candidates=tasks|profiles` helper for project-aware completion.

const configModule = require("@core/config")
const tasksModule = require("@core/tasks")
const types = require("@src/types")

const Completions = {}

Completions.shells = { "bash", "zsh", "fish", "powershell" }

--- Project-aware candidate lists used by the generated scripts.
function Completions.candidates(config: types.SherpaConfig, kind: string): { string }
	if kind == "tasks" then
		return tasksModule.names(config)
	elseif kind == "profiles" then
		return configModule.profileNames(config)
	end
	return {}
end

const BASH = [==[
_sherpa_complete() {
	local cur prev cmd word i
	local commands="init sync dev build run task check test ci doctor hooks add install update remove metadata schema completions help"
	local global_flags="--version --help --no-color"
	local flags=""
	local shell_cmd="${COMP_WORDS[0]:-sherpa}"
	COMPREPLY=()

	cur="${COMP_WORDS[COMP_CWORD]}"
	prev=""
	if (( COMP_CWORD > 0 )); then
		prev="${COMP_WORDS[COMP_CWORD-1]}"
	fi
	cmd=""
	if (( COMP_CWORD >= 1 )); then
		cmd="${COMP_WORDS[1]}"
	fi

	# Everything after `--` is forwarded verbatim.
	for ((i = 1; i < COMP_CWORD; i++)); do
		if [[ "${COMP_WORDS[i]}" == "--" ]]; then
			return 0
		fi
	done

	# Value completions for `--flag value` and `--flag=value`.
	local value_flag="" value_cur="" value_prefix=""
	if [[ "$cur" == "=" && "$prev" == --* ]]; then
		value_flag="$prev"
		value_prefix="="
	elif [[ "$cur" == --*=* ]]; then
		value_flag="${cur%%=*}"
		value_prefix="${cur%%=*}="
		value_cur="${cur#*=}"
	elif [[ "$prev" == "=" && COMP_CWORD -ge 2 ]]; then
		local prior="${COMP_WORDS[COMP_CWORD-2]}"
		if [[ "$prior" == --* ]]; then
			value_flag="$prior"
			value_cur="$cur"
		fi
	else
		case "$prev" in
			--preset|--runtime|--target|--test|--editor|--profile|--name|--format-version)
				value_flag="$prev"
				value_cur="$cur"
				;;
		esac
	fi

	if [[ -n "$value_flag" ]]; then
		case "$value_flag" in
			--preset)
				if [[ "$cmd" != "init" ]]; then return 0; fi
				COMPREPLY=( $(compgen -W "roblox-game roblox-plugin roblox-package lune-app lune-package lute-app lute-package" -- "$value_cur") )
				;;
			--runtime)
				if [[ "$cmd" != "init" ]]; then return 0; fi
				COMPREPLY=( $(compgen -W "roblox lune lute" -- "$value_cur") )
				;;
			--target)
				if [[ "$cmd" != "init" ]]; then return 0; fi
				COMPREPLY=( $(compgen -W "game plugin package general" -- "$value_cur") )
				;;
			--test)
				if [[ "$cmd" != "init" ]]; then return 0; fi
				COMPREPLY=( $(compgen -W "lune lute rocale none" -- "$value_cur") )
				;;
			--editor)
				if [[ "$cmd" != "init" ]]; then return 0; fi
				COMPREPLY=( $(compgen -W "vscode zed neovim none" -- "$value_cur") )
				;;
			--profile)
				if [[ "$cmd" != "dev" && "$cmd" != "build" ]]; then return 0; fi
				COMPREPLY=( $(compgen -W "$("$shell_cmd" completions --candidates=profiles 2>/dev/null)" -- "$value_cur") )
				;;
			--format-version)
				if [[ "$cmd" != "metadata" ]]; then return 0; fi
				COMPREPLY=( $(compgen -W "1" -- "$value_cur") )
				;;
			*)
				return 0
				;;
		esac
		if [[ -n "$value_prefix" ]]; then
			local index
			for ((index = 0; index < ${#COMPREPLY[@]}; index++)); do
				COMPREPLY[index]="${value_prefix}${COMPREPLY[index]}"
			done
		fi
		return 0
	fi

	# The command position.
	if (( COMP_CWORD == 1 )); then
		if [[ "$cur" == -* ]]; then
			COMPREPLY=( $(compgen -W "$global_flags" -- "$cur") )
		else
			COMPREPLY=( $(compgen -W "$commands" -- "$cur") )
		fi
		return 0
	fi

	if [[ " $commands " != *" $cmd "* ]]; then
		return 0
	fi

	# Flags of the selected command.
	if [[ "$cur" == -* ]]; then
		case "$cmd" in
			init) flags="$global_flags --preset --runtime --target --test --editor --name --yes --force --no-install" ;;
			sync) flags="$global_flags --force-rojo" ;;
			dev|build) flags="$global_flags --profile --dev" ;;
			doctor) flags="$global_flags --fix" ;;
			metadata) flags="$global_flags --format-version" ;;
			*) flags="$global_flags" ;;
		esac
		COMPREPLY=( $(compgen -W "$flags" -- "$cur") )
		return 0
	fi

	# Positional arguments.
	local positional=0
	for ((i = 2; i < COMP_CWORD; i++)); do
		word="${COMP_WORDS[i]}"
		if [[ "$word" != -* ]]; then
			positional=$((positional + 1))
		fi
	done

	case "$cmd" in
		task)
			if [[ $positional -eq 0 ]]; then
				COMPREPLY=( $(compgen -W "$("$shell_cmd" completions --candidates=tasks 2>/dev/null)" -- "$cur") )
			fi
			;;
		add|install|update|remove)
			if [[ $positional -eq 0 ]]; then
				COMPREPLY=( $(compgen -W "pkg tool" -- "$cur") )
			fi
			;;
		hooks)
			if [[ $positional -eq 0 ]]; then
				COMPREPLY=( $(compgen -W "install uninstall" -- "$cur") )
			fi
			;;
		help)
			if [[ $positional -eq 0 ]]; then
				COMPREPLY=( $(compgen -W "$commands" -- "$cur") )
			fi
			;;
		completions)
			if [[ $positional -eq 0 ]]; then
				COMPREPLY=( $(compgen -W "bash zsh fish powershell" -- "$cur") )
			fi
			;;
		init)
			if [[ $positional -eq 0 ]]; then
				COMPREPLY=( $(compgen -d -- "$cur") )
			fi
			;;
	esac
	return 0
}
complete -F _sherpa_complete sherpa
]==]

const ZSH = [==[
#compdef sherpa

_sherpa_tasks() {
	local -a tasks
	tasks=(${(f)"$(sherpa completions --candidates=tasks 2>/dev/null)"})
	_describe 'task' tasks
}

_sherpa_profiles() {
	local -a profiles
	profiles=(${(f)"$(sherpa completions --candidates=profiles 2>/dev/null)"})
	_describe 'profile' profiles
}

_sherpa() {
	local -a commands global_opts
	local curcontext="$curcontext" state line
	typeset -A opt_args

	commands=(
		'init:create a project'
		'sync:generate configs and IDE settings'
		'dev:dev server and watcher'
		'build:one-shot build'
		'run:run the entrypoint once'
		'task:run or list project tasks'
		'check:format and type checks'
		'test:run the test suite'
		'ci:run the fail-fast pipeline'
		'doctor:environment diagnostics'
		'hooks:install or remove the git hook'
		'add:add a package or tool'
		'install:install packages or tools'
		'update:update packages or tools'
		'remove:remove a package or tool'
		'metadata:print project metadata as JSON'
		'schema:print the sherpa.toml JSON Schema'
		'completions:print a shell completion script'
		'help:print help'
	)
	global_opts=(
		'--version[print the version]'
		'--help[print help]'
		'--no-color[disable ANSI colors]'
	)

	_arguments -C \
		"${global_opts[@]}" \
		'1:command:->command' \
		'*::arg:->args'

	case "$state" in
		command)
			_describe 'command' commands
			;;
		args)
			case "$words[1]" in
				init)
					_arguments "${global_opts[@]}" \
						'--preset=[project preset]:preset:(roblox-game roblox-plugin roblox-package lune-app lune-package lute-app lute-package)' \
						'--runtime=[project runtime]:runtime:(roblox lune lute)' \
						'--target=[project target]:target:(game plugin package general)' \
						'--test=[test runner]:runner:(lune lute rocale none)' \
						'--editor=[editor integration]:editor:(vscode zed neovim none)' \
						'--name=[project name]:name:' \
						'--yes[skip prompts and use defaults]' \
						'--force[overwrite sherpa.toml]' \
						'--no-install[skip rokit install]' \
						'1:directory:_directories'
					;;
				sync)
					_arguments "${global_opts[@]}" '--force-rojo[regenerate default.project.json]'
					;;
				dev|build)
					_arguments "${global_opts[@]}" \
						'--profile=[build profile]:profile:_sherpa_profiles' \
						'--dev[use the dev profile]'
					;;
				task)
					_arguments "${global_opts[@]}" '1:task:_sherpa_tasks'
					;;
				add|install|update|remove)
					_arguments "${global_opts[@]}" '1:selector:(pkg tool)'
					;;
				doctor)
					_arguments "${global_opts[@]}" '--fix[install tools and re-sync first]'
					;;
				hooks)
					_arguments "${global_opts[@]}" '1:action:(install uninstall)'
					;;
				metadata)
					_arguments "${global_opts[@]}" '--format-version=[output format version]:version:(1)'
					;;
				help)
					_arguments "${global_opts[@]}" '1:command:(init sync dev build run task check test ci doctor hooks add install update remove metadata schema completions help)'
					;;
				completions)
					_arguments "${global_opts[@]}" '1:shell:(bash zsh fish powershell)'
					;;
				*)
					_arguments "${global_opts[@]}"
					;;
			esac
			;;
	esac
}

if [ "$funcstack[1]" = "_sherpa" ]; then
	_sherpa "$@"
elif (( $+functions[compdef] )); then
	compdef _sherpa sherpa
fi
]==]

const FISH = [==[
function __sherpa_candidates
	set -l cmd sherpa
	set -l tokens (commandline -opc)
	if test (count $tokens) -gt 0
		set cmd $tokens[1]
	end
	command $cmd completions --candidates=$argv[1] 2>/dev/null
end

function __sherpa_tasks
	__sherpa_candidates tasks
end

function __sherpa_profiles
	__sherpa_candidates profiles
end

complete -c sherpa -f
complete -c sherpa -n "__fish_use_subcommand" -a "init" -d "create a project"
complete -c sherpa -n "__fish_use_subcommand" -a "sync" -d "generate configs and IDE settings"
complete -c sherpa -n "__fish_use_subcommand" -a "dev" -d "dev server and watcher"
complete -c sherpa -n "__fish_use_subcommand" -a "build" -d "one-shot build"
complete -c sherpa -n "__fish_use_subcommand" -a "run" -d "run the entrypoint once"
complete -c sherpa -n "__fish_use_subcommand" -a "task" -d "run or list project tasks"
complete -c sherpa -n "__fish_use_subcommand" -a "check" -d "format and type checks"
complete -c sherpa -n "__fish_use_subcommand" -a "test" -d "run the test suite"
complete -c sherpa -n "__fish_use_subcommand" -a "ci" -d "run the fail-fast pipeline"
complete -c sherpa -n "__fish_use_subcommand" -a "doctor" -d "environment diagnostics"
complete -c sherpa -n "__fish_use_subcommand" -a "hooks" -d "install or remove the git hook"
complete -c sherpa -n "__fish_use_subcommand" -a "add" -d "add a package or tool"
complete -c sherpa -n "__fish_use_subcommand" -a "install" -d "install packages or tools"
complete -c sherpa -n "__fish_use_subcommand" -a "update" -d "update packages or tools"
complete -c sherpa -n "__fish_use_subcommand" -a "remove" -d "remove a package or tool"
complete -c sherpa -n "__fish_use_subcommand" -a "metadata" -d "print project metadata as JSON"
complete -c sherpa -n "__fish_use_subcommand" -a "schema" -d "print the sherpa.toml JSON Schema"
complete -c sherpa -n "__fish_use_subcommand" -a "completions" -d "print a shell completion script"
complete -c sherpa -n "__fish_use_subcommand" -a "help" -d "print help"

complete -c sherpa -l version -d "print the version"
complete -c sherpa -l help -d "print help"
complete -c sherpa -l no-color -d "disable ANSI colors"

complete -c sherpa -n "__fish_seen_subcommand_from init" -l preset -r -a "roblox-game roblox-plugin roblox-package lune-app lune-package lute-app lute-package" -d "project preset"
complete -c sherpa -n "__fish_seen_subcommand_from init" -l runtime -r -a "roblox lune lute" -d "project runtime"
complete -c sherpa -n "__fish_seen_subcommand_from init" -l target -r -a "game plugin package general" -d "project target"
complete -c sherpa -n "__fish_seen_subcommand_from init" -l test -r -a "lune lute rocale none" -d "test runner"
complete -c sherpa -n "__fish_seen_subcommand_from init" -l editor -r -a "vscode zed neovim none" -d "editor integration"
complete -c sherpa -n "__fish_seen_subcommand_from init" -l name -r -d "project name"
complete -c sherpa -n "__fish_seen_subcommand_from init" -l yes -d "skip prompts and use defaults"
complete -c sherpa -n "__fish_seen_subcommand_from init" -l force -d "overwrite sherpa.toml"
complete -c sherpa -n "__fish_seen_subcommand_from init" -l no-install -d "skip rokit install"
complete -c sherpa -n "__fish_seen_subcommand_from init" -a "(__fish_complete_directories)"

complete -c sherpa -n "__fish_seen_subcommand_from sync" -l force-rojo -d "regenerate default.project.json"
complete -c sherpa -n "__fish_seen_subcommand_from dev build" -l profile -r -a "(__sherpa_profiles)" -d "build profile"
complete -c sherpa -n "__fish_seen_subcommand_from dev build" -l dev -d "use the dev profile"
complete -c sherpa -n "__fish_seen_subcommand_from doctor" -l fix -d "install tools and re-sync first"
complete -c sherpa -n "__fish_seen_subcommand_from metadata" -l format-version -r -a "1" -d "output format version"

complete -c sherpa -n "__fish_seen_subcommand_from task" -a "(__sherpa_tasks)" -d "project task"
complete -c sherpa -n "__fish_seen_subcommand_from add install update remove" -a "pkg tool" -d "dependency manager"
complete -c sherpa -n "__fish_seen_subcommand_from hooks" -a "install uninstall" -d "hook action"
complete -c sherpa -n "__fish_seen_subcommand_from help" -a "init sync dev build run task check test ci doctor hooks add install update remove metadata schema completions help" -d "command"
complete -c sherpa -n "__fish_seen_subcommand_from completions" -a "bash zsh fish powershell" -d "shell"
]==]

const POWERSHELL = [==[
# PowerShell completions for sherpa.
Register-ArgumentCompleter -Native -CommandName sherpa -ScriptBlock {
    param($wordToComplete, $commandAst, $cursorPosition)

    $commands = @(
        'init', 'sync', 'dev', 'build', 'run', 'task', 'check', 'test', 'ci',
        'doctor', 'hooks', 'add', 'install', 'update', 'remove', 'metadata',
        'schema', 'completions', 'help'
    )
    $globalFlags = @('--version', '--help', '--no-color')
    $commandFlags = @{
        'init' = @('--preset', '--runtime', '--target', '--test', '--editor', '--name', '--yes', '--force', '--no-install')
        'sync' = @('--force-rojo')
        'dev' = @('--profile', '--dev')
        'build' = @('--profile', '--dev')
        'doctor' = @('--fix')
        'metadata' = @('--format-version')
    }
    $presets = @('roblox-game', 'roblox-plugin', 'roblox-package', 'lune-app', 'lune-package', 'lute-app', 'lute-package')
    $valueCandidates = @{
        '--preset' = $presets
        '--runtime' = @('roblox', 'lune', 'lute')
        '--target' = @('game', 'plugin', 'package', 'general')
        '--test' = @('lune', 'lute', 'rocale', 'none')
        '--editor' = @('vscode', 'zed', 'neovim', 'none')
        '--format-version' = @('1')
    }
    $valueFlags = @('--preset', '--runtime', '--target', '--test', '--editor', '--name', '--profile', '--format-version')

    $elements = @($commandAst.CommandElements)
    $sherpa = 'sherpa'
    if ($elements.Count -gt 0) {
        $sherpa = $elements[0].Extent.Text.Trim("'`"")
    }
    $command = $null
    if ($elements.Count -gt 1) {
        $command = $elements[1].Extent.Text.Trim("'`"")
    }
    $prior = @()
    for ($i = 2; $i -lt $elements.Count; $i++) {
        $text = $elements[$i].Extent.Text.Trim("'`"")
        if ($i -eq $elements.Count - 1 -and $wordToComplete -ne '' -and $text -eq $wordToComplete) {
            continue
        }
        $prior += $text
    }
    if ($prior -contains '--') {
        return
    }
    $current = $wordToComplete
    $previous = $null
    if ($prior.Count -gt 0) {
        $previous = $prior[-1]
    }
    $atCommandPosition = ($elements.Count -lt 2) -or ($cursorPosition -le $elements[1].Extent.EndOffset)

    function Get-SherpaCandidates([string]$kind) {
        try {
            return @(& $sherpa completions --candidates=$kind 2>$null)
        } catch {
            return @()
        }
    }
    function Complete-From([string[]]$values, [string]$prefix, [string]$textPrefix, [string]$kind) {
        $results = @()
        foreach ($value in $values) {
            if ($value.StartsWith($prefix)) {
                $text = $textPrefix + $value
                $results += [System.Management.Automation.CompletionResult]::new($text, $text, $kind, $text)
            }
        }
        return $results
    }

    if ($current -match '^(--[A-Za-z0-9-]+)=(.*)$') {
        $flag = $Matches[1]
        $valueCurrent = $Matches[2]
        if ($flag -eq '--profile') {
            if ($command -ne 'dev' -and $command -ne 'build') { return }
            $kind = 'ParameterValue'
            $values = @(Get-SherpaCandidates 'profiles')
        } elseif ($valueCandidates.ContainsKey($flag)) {
            $kind = 'ParameterValue'
            $values = $valueCandidates[$flag]
        } else {
            return
        }
        return (Complete-From $values $valueCurrent ($flag + '=') $kind)
    }

    if ($valueFlags -contains $previous) {
        if ($previous -eq '--name') { return }
        if ($previous -eq '--preset' -and $command -ne 'init') { return }
        if ($previous -eq '--runtime' -and $command -ne 'init') { return }
        if ($previous -eq '--target' -and $command -ne 'init') { return }
        if ($previous -eq '--test' -and $command -ne 'init') { return }
        if ($previous -eq '--editor' -and $command -ne 'init') { return }
        if ($previous -eq '--profile' -and $command -ne 'dev' -and $command -ne 'build') { return }
        if ($previous -eq '--format-version' -and $command -ne 'metadata') { return }
        if ($previous -eq '--profile') {
            $values = @(Get-SherpaCandidates 'profiles')
        } else {
            $values = $valueCandidates[$previous]
        }
        return (Complete-From $values $current '' 'ParameterValue')
    }

    if ($atCommandPosition) {
        if ($current.StartsWith('-')) {
            return (Complete-From $globalFlags $current '' 'ParameterName')
        }
        return (Complete-From $commands $current '' 'Command')
    }

    if ($current.StartsWith('-')) {
        $flags = @($globalFlags)
        if ($commandFlags.ContainsKey($command)) {
            $flags += $commandFlags[$command]
        }
        return (Complete-From $flags $current '' 'ParameterName')
    }

    if ($commands -notcontains $command) {
        return
    }

    $positional = @($prior | Where-Object { -not $_.StartsWith('-') })
    switch ($command) {
        'task' {
            if ($positional.Count -eq 0) {
                return (Complete-From @(Get-SherpaCandidates 'tasks') $current '' 'ParameterValue')
            }
        }
        'add' {
            if ($positional.Count -eq 0) {
                return (Complete-From @('pkg', 'tool') $current '' 'ParameterValue')
            }
        }
        'install' {
            if ($positional.Count -eq 0) {
                return (Complete-From @('pkg', 'tool') $current '' 'ParameterValue')
            }
        }
        'update' {
            if ($positional.Count -eq 0) {
                return (Complete-From @('pkg', 'tool') $current '' 'ParameterValue')
            }
        }
        'remove' {
            if ($positional.Count -eq 0) {
                return (Complete-From @('pkg', 'tool') $current '' 'ParameterValue')
            }
        }
        'hooks' {
            if ($positional.Count -eq 0) {
                return (Complete-From @('install', 'uninstall') $current '' 'ParameterValue')
            }
        }
        'help' {
            if ($positional.Count -eq 0) {
                return (Complete-From $commands $current '' 'ParameterValue')
            }
        }
        'completions' {
            if ($positional.Count -eq 0) {
                return (Complete-From @('bash', 'zsh', 'fish', 'powershell') $current '' 'ParameterValue')
            }
        }
    }
}
]==]

--- The completion script for a shell, or nil when the shell is unsupported.
function Completions.script(shell: string): string?
	if shell == "bash" then
		return BASH
	elseif shell == "zsh" then
		return ZSH
	elseif shell == "fish" then
		return FISH
	elseif shell == "powershell" then
		return POWERSHELL
	end
	return nil
end

return table.freeze(Completions)
