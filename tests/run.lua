-- sci.pub.kit golden-file test runner (ADR 0002).
--
-- Run with `pixi run test`; `pixi run test-update` rewrites golden files.
-- Each fixture is a folder tests/fixtures/<name>/ holding doc.qmd (plus any
-- files it needs) and expect.yml:
--
--   formats: [latex, html]     # outputs compared with tests/golden/<name>.<ext>
--                              # latex -> .tex; html or *-html -> .html;
--                              # *-pdf (e.g. scipub-pdf) -> kept .tex, and the PDF
--                              # must be produced
--   pdf: true                  # also render plain `pdf` and check it was produced
--   dir: ../../../example      # optional: take the document from this folder
--                              # (relative to the fixture) instead of the fixture
--   doc: paper.qmd             # optional: document file name (default doc.qmd)
--   output_absent: ["..."]     # substrings that must not appear in any
--                              # compared output file (e.g. a MathJax script)
--   fail: false                # true: the render must fail
--   messages: ["scipub: ..."]  # substrings that must appear in render output
--   absent: ["scipub: ..."]    # substrings that must not appear
--   golden_should_differ: true # self-test: the golden file is deliberately wrong
--
-- Fixtures run one at a time, which is within the AGENTS.md rule 8 cap.

local path, system, utils = pandoc.path, pandoc.system, pandoc.utils

local UPDATE = os.getenv("SCIPUB_UPDATE") == "1"
local ROOT = system.get_working_directory()
local FIXTURES = path.join({ ROOT, "tests", "fixtures" })
local GOLDEN = path.join({ ROOT, "tests", "golden" })
local EXTENSIONS = path.join({ ROOT, "_extensions" })
local NODE_DIR = path.join({ EXTENSIONS, "scipub", "node" })
local WINDOWS = package.config:sub(1, 1) == "\\"

-- What a format produces: the file compared with its golden copy, and whether a
-- PDF must also exist.
local function outputs(fmt)
  if fmt == "latex" then return "tex", false end
  if fmt == "html" or fmt:match("%-html$") then return "html", false end
  if fmt:match("%-pdf$") then return "tex", true end
  error("tests/run.lua: unknown format in expect.yml: " .. fmt)
end

local function q(s) return '"' .. s .. '"' end

local function read(p)
  local f = io.open(p, "rb")
  if not f then return nil end
  local s = f:read("a")
  f:close()
  return s
end

local function write(p, s)
  local f = assert(io.open(p, "wb"))
  f:write(s)
  f:close()
end

-- Normalise line endings, and replace the content hash Quarto puts in asset
-- file names (e.g. bootstrap-<32 hex>.min.css): it differs between Windows and
-- Linux and between Quarto releases, and is boilerplate, not the document.
local HASH32 = "%-" .. string.rep("%x", 32) .. "%."
local function norm(s)
  return (s:gsub("\r\n", "\n"):gsub(HASH32, "-<hash>."))
end

local function run(cmd)
  local h = assert(io.popen(cmd .. " 2>&1"))
  local out = h:read("a")
  local ok, _, code = h:close()
  return ok == true and (code == nil or code == 0), out
end

local function is_dir(p)
  return pcall(system.list_directory, p)
end

-- Render outputs and caches that may sit in a source folder are not copied.
local SKIP = { ["_output"] = true, ["_freeze"] = true, [".quarto"] = true, ["node_modules"] = true }

local function copy_tree(src, dst)
  system.make_directory(dst, true)
  for _, name in ipairs(system.list_directory(src)) do
    if SKIP[name] then goto continue end
    local s, d = path.join({ src, name }), path.join({ dst, name })
    if is_dir(s) then copy_tree(s, d) else write(d, read(s)) end
    ::continue::
  end
end

-- expect.yml is parsed as a Pandoc metadata block, so no YAML library is needed.
local function to_lua(v)
  local t = utils.type(v)
  if t == "boolean" or t == "string" or t == "number" then return v end
  if t == "List" then
    local out = {}
    for i, x in ipairs(v) do out[i] = to_lua(x) end
    return out
  end
  return utils.stringify(v)
end

local function load_expect(dir)
  local text = read(path.join({ dir, "expect.yml" })) or ""
  local meta = pandoc.read("---\n" .. text .. "\n---\n", "markdown").meta
  local e = {}
  for k, v in pairs(meta) do e[k] = to_lua(v) end
  e.formats = e.formats or { "latex", "html" }
  e.messages = e.messages or {}
  e.absent = e.absent or {}
  e.output_absent = e.output_absent or {}
  return e
end

-- Fixtures share the repository's MathJax install (ADR 0003) instead of
-- copying 70 MB of node_modules into every temporary folder.
local function render(work, doc, fmt)
  local env = WINDOWS and ('set "SCIPUB_NODE_DIR=' .. NODE_DIR .. '" && ')
    or ("SCIPUB_NODE_DIR=" .. q(NODE_DIR) .. " ")
  return run(env .. "quarto render " .. q(path.join({ work, doc }))
    .. " --to " .. fmt .. " -M latex-auto-install:false")
end

local function diff(golden, actual)
  local _, out = run("git diff --no-index --no-color -- " .. q(golden) .. " " .. q(actual))
  return out
end

-- A one-line pointer to the usual fix, added to failure reports.
local function hint(out)
  if out:find("missing packages", 1, true) then
    return "\n(hint: a LaTeX package is missing. Run pixi run tex-deps; if the package is"
      .. " new to the kit, add it to tex-packages.txt first.)"
  end
  if out:find("scipub: MathJax for offline HTML maths is not installed", 1, true) then
    return "\n(hint: run pixi run scipub-math-setup)"
  end
  return ""
end

local failures, passed, failed = {}, 0, 0

local function fail(name, msg)
  failures[#failures + 1] = name .. ": " .. msg
end

local function run_fixture(name)
  local fixture = path.join({ FIXTURES, name })
  local e = load_expect(fixture)
  local src = e.dir and path.normalize(path.join({ fixture, e.dir })) or fixture
  local doc = e.doc or "doc.qmd"
  local stem = doc:gsub("%.qmd$", "")
  local ok_all = true
  system.with_temporary_directory("scipub-test", function(tmp)
    local work = path.join({ tmp, name })
    copy_tree(src, work)
    -- The extension sits next to the document, as `quarto add` would put it.
    if is_dir(EXTENSIONS) then copy_tree(EXTENSIONS, path.join({ work, "_extensions" })) end
    local log = {}

    for _, fmt in ipairs(e.formats) do
      local ext, needs_pdf = outputs(fmt)
      local ok, out = render(work, doc, fmt)
      log[#log + 1] = out
      if e.fail then
        if ok then fail(name, fmt .. " render succeeded but should fail"); ok_all = false end
      elseif not ok then
        fail(name, fmt .. " render failed:\n" .. out .. hint(out)); ok_all = false
      else
        if needs_pdf and not read(path.join({ work, stem .. ".pdf" })) then
          fail(name, fmt .. " produced no PDF:\n" .. out); ok_all = false
        end
        local actual_path = path.join({ work, stem .. "." .. ext })
        local actual = norm(read(actual_path) or "")
        for _, m in ipairs(e.output_absent) do
          if actual:find(m, 1, true) then
            fail(name, fmt .. " output contains forbidden text: " .. m); ok_all = false
          end
        end
        local golden_path = path.join({ GOLDEN, name .. "." .. ext })
        local golden = read(golden_path)
        if UPDATE and not e.golden_should_differ then
          write(golden_path, actual)
        elseif golden == nil then
          fail(name, "no golden file " .. golden_path .. " (run pixi run test-update)"); ok_all = false
        else
          local same = norm(golden) == actual
          if e.golden_should_differ then
            if same then fail(name, fmt .. " golden matched but the self-test expects a mismatch"); ok_all = false end
          elseif not same then
            write(actual_path, actual)
            fail(name, fmt .. " differs from golden:\n" .. diff(golden_path, actual_path)); ok_all = false
          end
        end
      end
    end

    if e.pdf and not e.fail then
      local ok, out = render(work, doc, "pdf")
      log[#log + 1] = out
      if not ok or not read(path.join({ work, stem .. ".pdf" })) then
        fail(name, "PDF render failed:\n" .. out .. hint(out)); ok_all = false
      end
    end

    local all = table.concat(log, "\n")
    for _, m in ipairs(e.messages) do
      if not all:find(m, 1, true) then fail(name, "expected message not found: " .. m); ok_all = false end
    end
    for _, m in ipairs(e.absent) do
      if all:find(m, 1, true) then fail(name, "unexpected message found: " .. m); ok_all = false end
    end
  end)
  return ok_all
end

local names = system.list_directory(FIXTURES)
table.sort(names)
for _, name in ipairs(names) do
  if is_dir(path.join({ FIXTURES, name })) then
    io.write(string.format("%-40s ", name))
    io.flush()
    local ok = run_fixture(name)
    print(ok and "ok" or "FAIL")
    if ok then passed = passed + 1 else failed = failed + 1 end
  end
end

print(string.format("\n%d passed, %d failed%s", passed, failed,
  UPDATE and " (golden files updated)" or ""))
for _, f in ipairs(failures) do print("\n--- " .. f) end
if #failures > 0 then os.exit(1) end
