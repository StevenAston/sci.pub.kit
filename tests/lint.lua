-- Syntax check for every Lua file in _extensions/ and tests/ (ADR 0002).
-- Run with `pixi run lint`. No luacheck: it needs LuaRocks.

local path, system = pandoc.path, pandoc.system
local ROOT = system.get_working_directory()
local checked, errors = 0, {}

local function walk(dir)
  local ok, entries = pcall(system.list_directory, dir)
  if not ok then return end
  for _, name in ipairs(entries) do
    local p = path.join({ dir, name })
    if name == "node_modules" then
      -- third-party JavaScript (ADR 0003): not ours to lint
    elseif name:match("%.lua$") then
      checked = checked + 1
      local _, err = loadfile(p)
      if err then errors[#errors + 1] = err end
    else
      walk(p)
    end
  end
end

walk(path.join({ ROOT, "_extensions" }))
walk(path.join({ ROOT, "tests" }))

print(string.format("lint: %d Lua files checked, %d errors", checked, #errors))
for _, e in ipairs(errors) do print("  " .. e) end
if #errors > 0 then os.exit(1) end
