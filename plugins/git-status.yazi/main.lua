local SIGNS = {
	dirty     = "~",
	clean     = "✓",
	untracked = "?",
}

local STYLES = {
	dirty     = "yellow",
	clean     = "green",
	untracked = "magenta",
}

local get_dirs = ya.sync(function(state)
	local dirs = {}
	for _, file in ipairs(cx.active.current.files) do
		if file.cha.is_dir then
			dirs[#dirs + 1] = tostring(file.url)
		end
	end
	return tostring(cx.active.current.cwd), dirs
end)

local save_results = ya.sync(function(state, cwd, results)
	state.results = state.results or {}
	state.results[cwd] = results
	ui.render()
end)

local clear_results = ya.sync(function(state, cwd)
	if state.results then
		state.results[cwd] = nil
	end
	ui.render()
end)

local is_active = ya.sync(function(state, cwd)
	return state.results and state.results[cwd] ~= nil
end)

local function has_git(dir)
	local child, _ = Command("git")
		:cwd(dir)
		:arg({ "rev-parse", "--is-inside-work-tree" })
		:stdout(Command.PIPED)
		:stderr(Command.PIPED)
		:output()
	return child and child.status and child.status.success
end

local function git_status(dir)
	local output, _ = Command("git")
		:cwd(dir)
		:arg({ "--no-optional-locks", "status", "--porcelain" })
		:stdout(Command.PIPED)
		:stderr(Command.PIPED)
		:output()
	if not output or not output.status.success then
		return nil
	end
	local stdout = output.stdout
	if stdout == "" then
		return "clean"
	end
	for line in stdout:gmatch("[^\r\n]+") do
		local signs = line:sub(1, 2)
		if signs:find("[MTDRC]") then
			return "dirty"
		end
	end
	return "untracked"
end

local function setup(state, opts)
	opts = opts or {}
	opts.order = opts.order or 1600

	Linemode:children_add(function(self)
		if not self._file.cha.is_dir or not self._file.in_current then
			return ""
		end

		local results = state.results
		if not results then
			return ""
		end

		local cwd = tostring(self._file.url.parent)
		local dir_results = results[cwd]
		if not dir_results then
			return ""
		end

		local path = tostring(self._file.url)
		local status = dir_results[path]
		if not status or SIGNS[status] == "" then
			return ""
		end

		if self._file.is_hovered then
			return ui.Line { " ", SIGNS[status] }
		end
		return ui.Line { " ", ui.Span(SIGNS[status]):style(ui.Style():fg(STYLES[status])) }
	end, opts.order)
end

local function entry()
	local cwd, dirs = get_dirs()

	if is_active(cwd) then
		clear_results(cwd)
		return
	end

	local results = {}
	for _, dir in ipairs(dirs) do
		if has_git(dir) then
			results[dir] = git_status(dir)
		end
	end

	save_results(cwd, results)
end

return { setup = setup, entry = entry }
