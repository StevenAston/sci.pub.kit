-- Install the LaTeX packages listed in tex-packages.txt into TinyTeX (ADR 0001).
-- Run with `pixi run tex-deps` after `pixi run quarto install tinytex`.
-- Used locally and in CI, so both get the same package list.

local path = pandoc.path
local WINDOWS = package.config:sub(1, 1) == "\\"

local function run(cmd)
  -- cmd.exe strips the outer quotes of a command that starts with a quote;
  -- wrapping the whole line keeps quoted program paths intact.
  if WINDOWS then cmd = '"' .. cmd .. '"' end
  local h = assert(io.popen(cmd .. " 2>&1"))
  local out = h:read("a")
  local ok, _, code = h:close()
  return ok == true and (code == nil or code == 0), out
end

local function q(s) return '"' .. s .. '"' end

-- Find tlmgr: TinyTeX's default install locations first (Quarto prefers
-- TinyTeX when it is installed), then whatever tlmgr is on PATH.
local candidates = {}
if WINDOWS then
  local appdata = os.getenv("APPDATA")
  if appdata then
    candidates[#candidates + 1] = q(path.join({ appdata, "TinyTeX", "bin", "windows", "tlmgr.bat" }))
  end
else
  local home = os.getenv("HOME") or ""
  for _, arch in ipairs({ "x86_64-linux", "aarch64-linux", "universal-darwin" }) do
    candidates[#candidates + 1] = q(path.join({ home, ".TinyTeX", "bin", arch, "tlmgr" }))
  end
end

candidates[#candidates + 1] = "tlmgr"

local tlmgr
for _, c in ipairs(candidates) do
  if run(c .. " --version") then tlmgr = c break end
end
if not tlmgr then
  print("tex-deps: tlmgr not found. Install TinyTeX first: pixi run quarto install tinytex")
  os.exit(1)
end

local pkgs = {}
for line in io.lines("tex-packages.txt") do
  line = line:gsub("%s+", "")
  if line ~= "" then pkgs[#pkgs + 1] = line end
end

print("tex-deps: installing " .. table.concat(pkgs, " ") .. " with " .. tlmgr)
local ok, out = run(tlmgr .. " install " .. table.concat(pkgs, " "))
print(out)
if not ok then os.exit(1) end
