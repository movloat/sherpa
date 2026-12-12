--!strict
-- Watcher for `src/` with debounce and resubscription to new subdirectories.
--
-- `fs.watch` in Lute is not recursive (verified on Windows), so we subscribe to
-- each subdirectory separately and rescan the tree on `rename` events.

local fs = require("@lute/fs")
local path = require("@std/path")
local task = require("@lute/task")

local fsExtra = require("@utils/fs_extra")

local Watcher = {}

export type Batch = {
	changed: boolean,
	renamed: boolean,
	--- Absolute paths of the files that changed, sorted.
	files: { string },
}

type Pending = {
	changed: boolean,
	renamed: boolean,
	files: { [string]: boolean },
}

export type Instance = {
	stop: (self: Instance) -> (),
}

--- Start a watcher over a set of paths (directories and files).
--- `onFlush` is called at most once per `debounceMs`.
function Watcher.new(roots: { string }, onFlush: (Batch) -> (), debounceMs: number?): Instance
	local handles: { fs.WatchHandle } = {}
	local watched: { [string]: boolean } = {}
	local pending: Pending = { changed = false, renamed = false, files = {} }
	local scheduled = false
	local stopped = false
	local interval = (debounceMs or 80) / 1000

	local flush: () -> ()

	local function schedule()
		if scheduled or stopped then
			return
		end
		scheduled = true
		task.delay(interval, function()
			flush()
		end)
	end

	local function subscribe(target: string)
		if stopped or watched[target] or not fsExtra.exists(target) then
			return
		end

		local ok, handle = pcall(fs.watch, target, function(filename: string, event: fs.WatchEvent)
			if stopped then
				return
			end

			if event.rename then
				pending.renamed = true
			else
				pending.changed = true
			end

			-- Absolute path: a task glob such as `data/**/*.json` needs the directory too, and a
			-- bare basename cannot be matched against it.
			local absolute = if filename == nil or filename == ""
				then target
				else path.format(path.join(target, filename))
			pending.files[absolute] = true
			schedule()
		end)

		if ok then
			table.insert(handles, handle)
			watched[target] = true
		end
	end

	local function subscribeTree(directory: string)
		subscribe(directory)
		if not fsExtra.isDir(directory) then
			return
		end

		for _, name in fsExtra.listNames(directory) do
			local child = path.format(path.join(directory, name))
			if fsExtra.isDir(child) then
				subscribeTree(child)
			end
		end
	end

	flush = function()
		scheduled = false
		if stopped then
			return
		end

		local current = pending
		pending = { changed = false, renamed = false, files = {} }

		if not current.changed and not current.renamed then
			return
		end

		if current.renamed then
			-- new directories may have appeared, so subscribe to them
			for _, root in roots do
				subscribeTree(root)
			end
		end

		local names: { string } = {}
		for name in current.files do
			table.insert(names, name)
		end
		table.sort(names)
		onFlush({ changed = current.changed, renamed = current.renamed, files = names })
	end

	for _, root in roots do
		subscribeTree(root)
	end

	return {
		stop = function()
			stopped = true
			for _, handle in handles do
				pcall(function()
					handle:close()
				end)
			end
			handles = {}
			watched = {}
		end,
	}
end

return table.freeze(Watcher)
