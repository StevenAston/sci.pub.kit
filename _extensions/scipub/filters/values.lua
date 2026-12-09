-- scipub values check (SPEC §6). Runs at post-quarto, after shortcodes.
--
-- Loads and validates the values file even when the text has no `val`, so a
-- broken or stale file always fails the render. Collects the keys that `val`
-- marked, removes the marker Spans, and warns about entries never used.

local values = require("../lib/values")

local function Pandoc(doc)
  local used = {}
  doc = doc:walk({
    Span = function(s)
      local key = s.attributes["data-scipub-val"]
      if key then
        used[key] = true
        return s.content
      end
    end,
  })

  local file = values.load(doc.meta)
  if file then
    local unused = {}
    for key in pairs(file.entries) do
      if not used[key] then unused[#unused + 1] = key end
    end
    table.sort(unused)
    local docname = pandoc.path.filename(quarto.doc.input_file)
    for _, key in ipairs(unused) do
      quarto.log.warning("scipub: " .. docname .. ": values: " .. file.name .. ": "
        .. key .. ": never used in the text")
    end
  end
  return doc
end

return { { Pandoc = Pandoc } }
