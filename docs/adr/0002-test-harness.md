# ADR 0002 — Test harness

- **Status:** Accepted (Steve, 2026-12-08)
- **Date:** 2026-12-08
- **Task:** T2
- **Owner:** Steven Aston

## Context

AGENTS.md rule 1 keeps Python, R and Node out of `_extensions/`. Tests live outside it, so they could use any language, but every extra runtime is another thing to install and keep working on Windows. Most tests are golden-file tests: render a fixture, compare the `.tex` and HTML with committed copies, and check that warnings and errors appear at the stated level (SPEC §8, §14).

Findings from trials on Linux (2026-12-08):

- `quarto run script.lua` runs Lua 5.4 inside Quarto's Pandoc 3.10 with the full `pandoc` module available: `pandoc.utils.sha1`, `pandoc.zip`, `pandoc.json`, `pandoc.system`. It can start other programs with `io.popen` and `os.execute`, so it can run `quarto render` on fixtures and `git diff --no-index` for readable diffs.
- Rendering the same document twice gave **byte-identical** `.tex` and HTML (`embed-resources: true`), so golden comparison is sound.
- HTML maths (including `\ce{}`) is rendered in the browser by MathJax 3 (`tex-chtml-full.js`). A golden HTML file proves the markup is right, not that it displays. Display needs a browser check (T3).

## Candidates evaluated

| | A. Lua runner via `quarto run` | B. Shell + PowerShell scripts | C. pytest, development-only |
| --- | --- | --- | --- |
| Extra runtime | None (Quarto only) | None, but two scripts | Python + pytest in a pixi feature |
| Same code on Windows and Linux | Yes | No (two implementations) | Yes |
| Readable failures | Good: unified diff via `git diff --no-index` | Fair | Very good |
| Fixtures expecting a warning or error | Capture render output, match `scipub:` messages | Awkward | Easy |
| Matches the language of the code under test | Yes | No | No |
| Maturity of tooling | Home-made runner (~150 lines) | Home-made | Mature |

`busted` (the usual Lua test framework) was considered and dropped: it needs LuaRocks, which is not part of Quarto and adds the runtime problem back.

## Decision

**A.** A single `tests/run.lua`, run as `pixi run test` (`quarto run tests/run.lua`):

1. Each fixture is a folder under `tests/fixtures/<name>/` with `doc.qmd`, optional `_values.yml`, and an `expect.yml` saying which outputs to compare and which `scipub:` warnings/errors must (or must not) appear, and whether the render should fail.
2. The runner renders each fixture to LaTeX and HTML, normalises line endings, compares with `tests/golden/<name>.{tex,html}`, and prints a unified diff on mismatch.
3. `pixi run test-update` rewrites golden files. Every golden change is reviewed in the pull request.
4. Parallelism capped at `max(1, floor(0.5 × logical CPUs))` (AGENTS.md rule 8).
5. Lint: `quarto run tests/lint.lua` checks Lua syntax by loading each file with `loadfile`. A real linter (luacheck) needs LuaRocks, so it is left out unless Steve wants it.

## Consequences

- Running the tests needs nothing but pixi and Quarto.
- **Amended 2026-12-08 (Steve):** Python is allowed in the repository outside `_extensions/` for development and provenance scripts (for example `example/figures/make_arrhenius.py`). It must never be needed to render a paper or run the tests.
- We maintain a small runner. If it outgrows ~300 lines or needs features a framework gives for free, revisit C.
- **Unverified until implementation:** `io.popen` and exit-code handling under `quarto run` on Windows. CI on Windows is the test.
- HTML display of `\ce{}` and maths is checked separately (headless browser or Steve's visual check in T3), not by golden files.
