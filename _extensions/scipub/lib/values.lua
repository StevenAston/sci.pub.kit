-- Values file (SPEC §6): read, validate and stale-check `_values.yml`.
-- Shared by the `val` shortcode and filters/values.lua, which cannot share
-- Lua state, so each loads the file itself.

local units = require("../lib/units")

local M = {}

local ENTRY_FIELDS = {
  value = true, unit = true, digits = true, sig = true, sign = true,
  imp = true, source = true, note = true,
}
local SOURCE_FIELDS = { kind = true, ref = true, hash = true }
local KINDS = { run = true, registry = true, file = true, assumption = true }

-- Pandoc reads YAML strings as CommonMark, which turns `J*mol^-1*K^-1` or
-- `_x_` into emphasis and drops keys ending in `_`. Swap `*` and `_` for
-- private-use characters while parsing and swap them back afterwards.
local SWAP = { ["*"] = "\u{E02A}", ["_"] = "\u{E05F}" }
local function unswap(s)
  return (s:gsub("\u{E02A}", "*"):gsub("\u{E05F}", "_"))
end

local function read_file(p)
  local f = io.open(p, "rb")
  if not f then return nil end
  local s = f:read("a")
  f:close()
  return s
end

-- A string or number field. Anything CommonMark turned into markup (code,
-- links, raw HTML, lists) is refused rather than silently flattened.
local function text(v)
  local t = pandoc.utils.type(v)
  if t == "Inlines" then
    for _, el in ipairs(v) do
      if el.t ~= "Str" and el.t ~= "Space" and el.t ~= "SoftBreak" then return nil end
    end
    return unswap(pandoc.utils.stringify(v))
  end
  if t == "string" or t == "number" then return unswap(tostring(v)) end
  return nil
end

-- `source.ref` paths are repository-relative: the nearest folder above the
-- values file that holds `.git`, else the values file's own folder.
local function source_root(dir)
  local d = dir
  while true do
    local ok, names = pcall(pandoc.system.list_directory, d)
    if ok then
      for _, n in ipairs(names) do
        if n == ".git" then return d end
      end
    end
    local up = pandoc.path.directory(d)
    if up == d then return dir end
    d = up
  end
end

-- A file is current if source.hash matches the SHA-1 of its bytes, or of its
-- bytes with CRLF turned into LF, so a Windows checkout is not stale.
local function is_current(bytes, hash)
  return pandoc.utils.sha1(bytes) == hash
    or pandoc.utils.sha1((bytes:gsub("\r\n", "\n"))) == hash
end

local function check_entry(vname, key, raw, root)
  local label = "values: " .. vname .. ": " .. key
  local function bad(msg) units.error(label, msg) end

  if pandoc.utils.type(raw) ~= "table" then
    bad("must be a mapping with value, digits or sig, and source")
  end
  local f, src = {}, nil
  for k, v in pairs(raw) do
    k = unswap(k)
    if not ENTRY_FIELDS[k] then bad("unknown field " .. k) end
    if k == "source" then
      src = v
    else
      f[k] = text(v)
      if not f[k] or f[k] == "" then bad(k .. " must be a plain number or text") end
    end
  end

  if not f.value then bad("value is required") end
  if f.digits and f.sig then bad("give digits or sig, not both") end
  if not f.digits and not f.sig then bad("digits or sig is required") end
  if f.imp and not f.unit then bad("imp needs a unit") end

  if pandoc.utils.type(src) ~= "table" then bad("source is required, with kind and ref") end
  local s = {}
  for k, v in pairs(src) do
    k = unswap(k)
    if not SOURCE_FIELDS[k] then bad("unknown field source." .. k) end
    s[k] = text(v)
    if not s[k] or s[k] == "" then bad("source." .. k .. " must be plain text") end
  end
  if not s.kind then bad("source.kind is required") end
  if not KINDS[s.kind] then bad("source.kind must be run, registry, file or assumption") end
  if not s.ref then bad("source.ref is required") end

  if s.kind == "file" then
    if not s.hash then bad("source.hash is required for a file source") end
    local hash = s.hash:lower()
    if not hash:match("^" .. string.rep("%x", 40) .. "$") then
      bad("source.hash must be 40 hexadecimal digits (SHA-1)")
    end
    local rel = s.ref:match("^([^#]*)"):match("^%s*(.-)%s*$")
    if rel == "" then bad("source.ref needs a file path before any #locator") end
    local bytes = read_file(pandoc.path.join({ root, rel }))
    if not bytes then bad("source file " .. rel .. " not found") end
    if not is_current(bytes, hash) then
      bad("stale source " .. rel .. " (its SHA-1 no longer matches source.hash; regenerate the values file)")
    end
  end

  -- Formatting here validates value, unit, digits/sig, sign and imp with
  -- messages naming the key, and gives T8 the displayed value.
  local opts = { digits = f.digits, sig = f.sig, sign = f.sign, imp = f.imp }
  local display
  if f.unit then
    display = units.format_qty(label, f.value, f.unit, opts)
  else
    local n = units.format_num(label, f.value, opts)
    display = { tex = "\\num{" .. n.tex .. "}", html = n.html }
  end

  return {
    key = key, value = f.value, unit = f.unit, note = f.note,
    kind = s.kind, ref = s.ref, display = display,
  }
end

-- Path of the values file: `scipub-values` in the metadata, relative to the
-- document, or `_values.yml` beside it. Returns path and whether it was set.
local function values_path(meta)
  local dir = pandoc.path.directory(quarto.doc.input_file)
  local opt = meta and meta["scipub-values"]
  if opt then return pandoc.path.join({ dir, pandoc.utils.stringify(opt) }), true end
  return pandoc.path.join({ dir, "_values.yml" }), false
end

local cache = {}

-- Returns { name = <file name>, entries = { [key] = entry } }, or nil when no
-- values file exists and none was asked for.
function M.load(meta)
  local p, explicit = values_path(meta)
  if cache[p] ~= nil then return cache[p] or nil end

  local raw = read_file(p)
  if not raw then
    if explicit then units.error("values", "values file " .. p .. " not found") end
    cache[p] = false
    return nil
  end

  local vname = pandoc.path.filename(p)
  raw = raw:gsub("^\239\187\191", ""):gsub("^%-%-%-[ \t]*\r?\n", "")
  local ok, parsed = pcall(pandoc.read, "---\n" .. raw:gsub("[%*_]", SWAP) .. "\n---\n",
    "commonmark+yaml_metadata_block")
  if not ok then units.error("values: " .. vname, "cannot read the YAML: " .. tostring(parsed)) end

  local entries, any = {}, false
  local root = source_root(pandoc.path.directory(p))
  for k, v in pairs(parsed.meta) do
    local key = unswap(k)
    if not key:match("^[%w_%-]+[%w_%-%.]*$") or key:find("..", 1, true) or key:sub(-1) == "." then
      units.error("values: " .. vname, "invalid key " .. key .. " (use dotted names such as stage0.bof.gain)")
    end
    entries[key] = check_entry(vname, key, v, root)
    any = true
  end
  -- A file that is not a YAML mapping reads as an empty metadata block.
  if not any then
    for line in raw:gmatch("[^\r\n]+") do
      if line:match("%S") and not line:match("^%s*#") then
        units.error("values: " .. vname, "expected a mapping of dotted keys to entries")
      end
    end
  end

  cache[p] = { name = vname, entries = entries }
  return cache[p]
end

return M
