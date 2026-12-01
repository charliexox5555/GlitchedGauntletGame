--!strict
-- Run from the repo root: lune run tools/checks/compile_src.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local checked, failures = 0, 0

local function check(folder: string)
	for _, name in fs.readDir(folder) do
		local path = folder .. "/" .. name
		if fs.isDir(path) then
			check(path)
		elseif name:sub(-5) == ".luau" then
			checked += 1
			local ok, message = pcall(luau.compile, fs.readFile(path))
			if not ok then
				failures += 1
				warn(`{path}: {message}`)
			end
		end
	end
end

check("src")
assert(failures == 0, `{failures} of {checked} Luau files failed to compile`)
print(`Compiled {checked} Luau files`)
