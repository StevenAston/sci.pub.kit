# Changelog

All notable changes to this project are recorded here. Versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.1.0] - 2026-12-09

### Added
- Zenodo deposit workflow (T10, ADR 0004): a reusable workflow that renders the paper on a `paper-v*` tag and creates a **draft** on zenodo.org or the Sandbox (PDF first, HTML and source archive) with metadata from `zenodo.yml`; it never publishes. A dry run builds the files and request bodies as an artifact without calling Zenodo. Offline test against a loopback imitation of the API (`pixi run test-zenodo`).
- A complete example covering every shortcode and all four value source kinds, plus installation and authoring instructions (T9).
- Generated provenance appendix with each rendered value's sources and sections, and each figure's files and optional run keys (T8).
- Checks (T7): bare number with unit and hand-written citation warnings, with `[…]{.literal}` suppression; Unicode error for PDF (characters neither native to pdfLaTeX nor in the preamble table); unknown citation key error; all `scipub:` warnings listed in one summary block with a count.
- Values file and `val` shortcode (T6): `_values.yml` with flat dotted keys, checked in Lua against `schema/values.schema.json`; `val` formats like `qty`/`num`; the render fails on a missing key, an invalid entry or a stale `file` source (SHA-1, CRLF-tolerant) and warns about unused entries.
- SI quantity (`qty`) and number (`num`) shortcodes with `siunitx` macro mapping, unbreakable HTML narrow no-break spacing, comma thousands separators, and Imperial parenthetical conversions across length, mass, pressure, temperature and volume (T5).
- Chemistry and physical-unit shortcodes in paragraphs and headings (T4). Simple formulas use HTML subscripts. Ions, reactions and physical units use offline SVG. The PDF renders both shortcodes with pdfLaTeX.
- Repository scaffold: pixi environment with Quarto from conda-forge, CI on Windows and Ubuntu, licence, ADR template (T1).
- Toolchain (ADR 0001): Quarto 1.11 via pixi, pinned TinyTeX in CI, `tex-packages.txt` preinstall, `latex-auto-install: false` in tests (T2).
- Test harness (ADR 0002): Lua golden-file runner (`pixi run test`, `pixi run test-update`), Lua syntax lint, smoke and self-test fixtures (T2).
- `scipub-pdf` and `scipub-html` formats: pdfLaTeX preamble (mhchem, siunitx, Unicode table), numeric and author–date CSL styles (Elsevier, CC BY-SA 3.0), example paper, example and author-date fixtures (T3).
- House style for `scipub-pdf` after the AASTeX two-column look: title block, running header with `status:`, centred headings, caption style, blue links, reference list; `two-column: false`; `.wide` and `fig-env="figure*"` for full-width material (T3b).
- Offline HTML maths (ADR 0003): formulas become inline SVG at build time with MathJax 4 under Node; `pixi run scipub-math-setup`; `scipub-html-math: cdn` opt-out (T3c).
