-- Unit tests for the values-file YAML reader (_extensions/scipub/lib/yaml.lua).
-- Run by `pixi run test` before the fixtures. Cases come from PyYAML 6
-- `safe_dump` output and from the T6 review's failure scenarios.

local yaml = dofile(pandoc.path.join({ pandoc.system.get_working_directory(),
  "_extensions", "scipub", "lib", "yaml.lua" }))

local failures, count = {}, 0

local function check(name, cond, detail)
  count = count + 1
  if not cond then failures[#failures + 1] = name .. (detail and (": " .. detail) or "") end
end

local function parse(name, text)
  local doc, err = yaml.parse(text)
  if not doc then failures[#failures + 1] = name .. ": unexpected error: " .. tostring(err) end
  count = count + 1
  return doc
end

local function rejects(name, text, fragment)
  local doc, err = yaml.parse(text)
  check(name, doc == nil and err and err:find(fragment, 1, true) ~= nil,
    doc and "parsed, should fail" or ("error was: " .. tostring(err)))
end

local function scalar(map, ...)
  local node = map
  for _, k in ipairs({ ... }) do
    node = node and node.kind == "map" and node.items[k] or nil
  end
  return node and node.kind == "scalar" and node.text or nil, node
end

-- PyYAML safe_dump defaults: sorted keys, wrapped plain scalar, \x escapes,
-- multi-line single-quoted string.
local d = parse("pyyaml default", [[
stage0.bof.gain_uncal:
  digits: 2
  note: Calibrated against run 12 using the corrected baseline from the second campaign,
    which removed the drift seen in May.
  sign: always
  source:
    hash: 0123456789abcdef0123456789abcdef01234567
    kind: file
    ref: reports/stage0_summary.csv#row=bof,col=gain_uncal
  unit: '%'
  value: 0.012345678901234
stage0.t:
  digits: 0
  imp: "\xB0F"
  note: 'Line one

    line two: ok'
  source:
    kind: assumption
    ref: '- yes: #1'
  unit: "\xB0C"
  value: 85
x.big:
  sig: 2
  source:
    kind: run
    ref: r
  value: 1.5e-05
]])
if d then
  check("key order", table.concat(d.keys, ",") == "stage0.bof.gain_uncal,stage0.t,x.big", table.concat(d.keys, ","))
  check("wrapped plain", scalar(d, "stage0.bof.gain_uncal", "note") ==
    "Calibrated against run 12 using the corrected baseline from the second campaign, which removed the drift seen in May.",
    scalar(d, "stage0.bof.gain_uncal", "note"))
  check("value verbatim", scalar(d, "stage0.bof.gain_uncal", "value") == "0.012345678901234")
  check("exponent verbatim", scalar(d, "x.big", "value") == "1.5e-05")
  check("single-quoted %", scalar(d, "stage0.bof.gain_uncal", "unit") == "%")
  check("ref with # and _", scalar(d, "stage0.bof.gain_uncal", "source", "ref") ==
    "reports/stage0_summary.csv#row=bof,col=gain_uncal")
  check("\\x escape", scalar(d, "stage0.t", "unit") == "°C", scalar(d, "stage0.t", "unit"))
  check("multi-line single-quoted", scalar(d, "stage0.t", "note") == "Line one\nline two: ok",
    scalar(d, "stage0.t", "note"))
  check("block markers kept", scalar(d, "stage0.t", "source", "ref") == "- yes: #1")
  local _, digits = scalar(d, "x.big", "sig")
  check("plain is unquoted", digits and digits.quoted == false)
  local _, unit = scalar(d, "stage0.bof.gain_uncal", "unit")
  check("quoted flag", unit and unit.quoted == true)
  check("line numbers", d.items["stage0.t"].line == 12, tostring(d.items["stage0.t"].line))
end

-- Values that Pandoc's Markdown metadata reader altered (T6 review).
local m = parse("markdown-sensitive strings", [[
a.b:
  value: "- 12.3"
  note: "a &amp; b \\[1\\] 2024. *x* _y_"
  ref: 1) run
  unit: J*mol^-1*K^-1
c.d:
  note: >
    Calibrated against
    run 12.

    Second paragraph.
  ref: |-
    line one
    line two
  hash: "\u00e9\t\"q\" \\"
]])
if m then
  check("quoted minus kept", scalar(m, "a.b", "value") == "- 12.3", scalar(m, "a.b", "value"))
  check("entities and escapes literal", scalar(m, "a.b", "note") == "a &amp; b \\[1\\] 2024. *x* _y_",
    scalar(m, "a.b", "note"))
  check("list-like plain", scalar(m, "a.b", "ref") == "1) run")
  check("units with *", scalar(m, "a.b", "unit") == "J*mol^-1*K^-1")
  check("folded block", scalar(m, "c.d", "note") == "Calibrated against run 12.\nSecond paragraph.\n",
    scalar(m, "c.d", "note"))
  check("literal block strip", scalar(m, "c.d", "ref") == "line one\nline two", scalar(m, "c.d", "ref"))
  check("double-quoted escapes", scalar(m, "c.d", "hash") == "é\t\"q\" \\", scalar(m, "c.d", "hash"))
end

-- PyYAML 6 wrapping a long double-quoted string (escaped line break, then an
-- escaped space) and a plain string holding backslashes.
local w = parse("pyyaml wrapped double-quoted", [[
a.b:
  note: "Measured at 85 \xB0C in the second campaign, after the baseline drift correction\
    \ from May was applied to every run."
  ref: C:\data\xyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyy\
    tail with more words after the backslash here
  hash: "ends with a backslash\\
    then a plain break"
]])
if w then
  check("escaped break", scalar(w, "a.b", "note") ==
    "Measured at 85 °C in the second campaign, after the baseline drift correction from May was applied to every run.",
    scalar(w, "a.b", "note"))
  check("plain backslashes", scalar(w, "a.b", "ref") ==
    "C:\\data\\x" .. string.rep("y", 70) .. "\\ tail with more words after the backslash here",
    scalar(w, "a.b", "ref"))
  check("escaped backslash then break", scalar(w, "a.b", "hash") == "ends with a backslash\\ then a plain break",
    scalar(w, "a.b", "hash"))
end

-- Layout the review found rejected or truncated.
local b = parse("leading blank, comments, document start", "\n# generated\n--- # start\n\na.b:   # entry\n  value: 1 # one\n\n...\n")
if b then
  check("comment stripped", scalar(b, "a.b", "value") == "1", scalar(b, "a.b", "value"))
end
local e = parse("empty mapping", "{}\n")
check("empty mapping has no keys", e and #e.keys == 0)
local c = parse("comment-only file", "# nothing yet\n")
check("comment-only has no keys", c and #c.keys == 0)
local n = parse("null note", "a.b:\n  note:\n  value: 1\n")
check("empty value is null", n and n.items["a.b"].items.note.kind == "null")
local crlf = parse("CRLF values file", "a.b:\r\n  value: 2\r\n")
check("CRLF line endings", crlf and scalar(crlf, "a.b", "value") == "2")

-- Outside the subset: errors that name the line, never silent loss.
rejects("second document", "a.b:\n  value: 1\n---\nc.d:\n  value: 2\n", "line 3")
rejects("content after ...", "a.b:\n  value: 1\n...\nc.d:\n  value: 2\n", "line 4")
rejects("duplicate key", "a.b:\n  value: 1\na.b:\n  value: 99\n", "duplicate key a.b")
rejects("duplicate field", "a.b:\n  value: 1\n  value: 2\n", "duplicate key value")
rejects("alias", "a.b:\n  source: *s\n", "line 2")
rejects("anchor", "a.b: &s\n  value: 1\n", "line 1")
rejects("flow mapping", "a.b: {value: 1}\n", "line 1")
rejects("sequence", "a.b:\n  - 1\n", "line 2")
rejects("tab indent", "a.b:\n\tvalue: 1\n", "line 2")
rejects("bad indent", "a.b:\n    value: 1\n  sig: 2\n", "line 3")
rejects("unclosed quote", "a.b:\n  note: 'open\n", "line 2")
rejects("text after quote", "a.b:\n  note: 'x' y\n", "line 2")
rejects("top-level scalar", "just text\n", "line 1")

print(string.format("yaml subset: %d checks, %d failed", count, #failures))
for _, f in ipairs(failures) do print("  " .. f) end
if #failures > 0 then os.exit(1) end
