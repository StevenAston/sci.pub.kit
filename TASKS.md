# TASKS — sci.pub.kit

Statuses: `todo` · `doing (<agent/model>)` · `review` · `done` · `blocked (<reason>)`. Agents set `doing`, then `done` once tests and lint pass. Tasks marked **CHECKPOINT** go to `review` and wait for Steve, who alone sets them `done`. There are three checkpoints: foundation (T2, T3); authoring features, house style and example (T3b, T3c, T9); Zenodo release (T10). Rules are in `AGENTS.md`; scope and design are in `SPEC.md`.

---

## Checkpoint 1 — foundation

### T1 — Scaffold the repository

- **Depends:** —
- **Status:** done — scaffold with pixi + Quarto 1.11.9 (Pandoc 3.10) from conda-forge; `pixi run quarto-version` verified on Windows (Steve) and Linux; CI green on both at `0c90615`. Landed directly on `main` (branch renamed during first push; Steve chose to keep it).
- **Spec:** §4.1, §11
- **Do:** `git init`; `pixi.toml` (platforms `win-64`, `linux-64`; `quarto` from conda-forge if available, otherwise record the gap and stop for T2), committed `pixi.lock`; the §4.1 folders with only what this task needs; `.gitignore` (render outputs, `_freeze/`, TinyTeX cache); `.gitattributes` normalising line endings for golden files; `LICENSE` (MIT); `README.md` stub; `CHANGELOG.md`; `docs/adr/0000-template.md` copied in form from e2.geothermal.seal; GitHub Actions CI on Windows and Ubuntu using `prefix-dev/setup-pixi` that runs `quarto --version`. Steve creates the GitHub remote; the agent does not.
- **Done when:** `pixi install` and `pixi run quarto --version` succeed locally on Windows and in CI on both operating systems, and the Commands section of `AGENTS.md` matches reality.

### T2 — Toolchain and test harness (ADR 0001, ADR 0002) — CHECKPOINT 1

- **Depends:** T1
- **Status:** done (approved by Steve, 2026-12-08) — ADRs 0001 (B) and 0002 (A) accepted; Lua golden-file runner, lint, `tex-deps`, smoke and broken-golden self-test fixtures, `tex-packages.txt` (koma-script, caption, mhchem, siunitx, newunicodechar) and pinned TinyTeX-1 CI. CI green on Windows and Ubuntu at `2ff31a9` (run #6); `pixi run test` passes locally on Windows after `pixi run tex-deps`.
- **Spec:** §2, §11, §14
- **Do:** ADR 0001 — Quarto version pin; TinyTeX install method and version pin for CI; the list of LaTeX packages to preinstall (mhchem, siunitx, newunicodechar, hyperref and their dependencies); whether Quarto on conda-forge is adequate on both platforms or another install route is needed. ADR 0002 — how tests run without putting Python in the extension: candidates are a Lua runner, Quarto's own render plus a shell/PowerShell comparison script, or a dev-only pytest environment outside `_extensions/`. Compare on Windows support, golden-file diffing and how clearly failures read. Implement the chosen harness with one passing smoke test that renders an empty document.
- **Done when:** Steve approves ADRs 0001 and 0002; CI on both operating systems installs the pinned TinyTeX with the preinstalled package list, renders the smoke document to PDF with pdfLaTeX without any network package fetch, and the harness reports a deliberately broken golden file as a failure.

### T3 — Extension skeleton and plain formats — CHECKPOINT 1

- **Depends:** T2
- **Status:** done (approved by Steve via merge of PR #1, 2026-12-08) — formats, preamble, CSL styles, example paper and fixtures; CI green on Windows and Ubuntu.
- **Spec:** §4, §7.1, §7.2
- **Do:** `_extensions/scipub/_extension.yml` declaring `scipub-pdf` and `scipub-html`; `latex/preamble.tex` (mhchem v4, siunitx with the §5 number formatting, `newunicodechar` table, hyperref); `html/mathjax.html` loading mhchem; numeric CSL as default with an author–date CSL alongside; `example/` with a minimal `paper.qmd`, `_quarto.yml`, a three-entry CSL-JSON bibliography of real references, one figure (PDF and SVG), one table and one display equation containing `\ce{}`.
- **Done when:** `quarto render example/` produces a PDF via pdfLaTeX and an HTML page on both CI platforms; the equation's `\ce{}` renders in both (checked in the `.tex` and by the presence of MathJax mhchem output in a headless check, or by Steve's visual check recorded in the PR if the harness cannot do it); switching to author–date is a one-line change in `_quarto.yml` and is shown working in a fixture; golden `.tex` and HTML committed.

## Checkpoint 2 — authoring features and example

### T3b — House style for the PDF (AASTeX-like) — CHECKPOINT 2

- **Depends:** T3
- **Status:** done (approved by Steve, 2026-12-08; CI run #10 green on Windows and Ubuntu) — article class with `\twocolumn[...]` title block (bold title, small-capital author links with ORCID icons, italic affiliations, centred ABSTRACT, *Keywords:*), "Draft version ‹date›" header overridable by `status:`, page number top right from page 2, centred capitalised section headings and italic subsections, "**Figure 1.**" small captions with table captions above, muted-blue links, small ragged-right reference list. One column with `two-column: false` (not `columns`, which is Pandoc's line-wrap option). Lua filter turns tables into `table` floats in two columns; `.wide` gives `table*` for tables and a `strip` for anything else; full-width figures via `fig-env="figure*"`. New TeX packages: orcidlink, pgf, titlesec, fancyhdr, sttools. Fixtures `style-wide` and `style-onecolumn`. Verified on Linux with a bare TinyTeX-1 plus `tex-deps`, auto-install off.
- **Spec:** §7.1
- **Do:** restyle `scipub-pdf` after the AASTeX 6.31 two-column look (reference: arXiv:2401.18080v3 supplied by Steve), built on Quarto's own LaTeX template and our preamble, not on the AASTeX or REVTeX classes. Two columns by default, one column as a documented option; Computer Modern; US Letter; running header "Draft version ‹date›" top left (overridable by a `status:` field) and page number top right; title block with bold centred title, author names in small capitals as links with ORCID icons, italic affiliations, centred ABSTRACT over a full-width indented block, italic *Keywords:* line; numbered sections centred in capitals, subsections centred in italics; captions "**Figure 1.**" in small type; full-width figures, tables and equations available; muted-blue links without boxes; REFERENCES heading centred, hanging indent, small type. Citations stay numeric. HTML is unchanged. New LaTeX packages go in `tex-packages.txt`.
- **Done when:** the example renders in the new style on both CI platforms with auto-install off; a fixture covers one-column mode, a full-width figure and a custom `status:` line; goldens updated; Steve has compared the example PDF with the reference and approved it.

### T3c — Offline maths in HTML (ADR 0003) — CHECKPOINT 2

- **Depends:** T3
- **Status:** done (approved by Steve via merge of PR #3, 2026-12-08; CI #14 and #15 green on Windows and Ubuntu) — ADR 0003 accepted. `filters/htmlmath.lua` (post-render, HTML) sends all formulas to `node/tex2svg.mjs` (MathJax 4.1.3 + mhchem font extension, pinned in `package-lock.json`) in one call and inlines the SVG plus one stylesheet; `scipub-html-math: cdn` opts out; missing Node/MathJax fails with a `scipub:` error. `nodejs` 26 added to pixi; `pixi run scipub-math-setup`; CI installs and caches it; test runner shares one install via `SCIPUB_NODE_DIR`; `output_absent:` check on the example. Verified on Linux: deterministic goldens, anchors and links intact, example page renders fully offline with no network requests.
- **Spec:** §7.2
- **Do:** ADR 0003 — render every formula in `scipub-html` to inline SVG at build time with MathJax 4 under Node, so the page needs no JavaScript or network for maths (Zenodo archive). Cover: Node from conda-forge via pixi, the MathJax package and version pin, where the script lives and how projects get it, how `\ce`/`\pu` (mhchem) and equation numbers/cross-references survive, and the change to AGENTS.md rule 1 (Node becomes allowed for this step). Implement after Steve approves the ADR.
- **Done when:** Steve approves ADR 0003; the example HTML contains no MathJax script and no `\(`/`\[` source, renders every formula including `\ce{}` as SVG (checked in a headless browser with the network blocked), and goldens and CI pass on both platforms.

### T4 — `ce` and `pu` shortcodes

- **Depends:** T3
- **Status:** done — `ce` and `pu` shortcodes in paragraphs and headings (plain HTML `<sub>` for simple formulas, offline SVG otherwise; mhchem `\ce` and siunitx-backed `\pu` in pdfLaTeX), quoting/escaping docs, and 4 fixtures; CI green on Windows and Ubuntu at `eff3d3f`.
- **Spec:** §5
- **Do:** shortcodes emitting `\ce{}`/`\pu{}` for LaTeX; inline and in headings; argument quoting and escaping rules documented in README. **HTML (Steve, 2026-12-08):** simple formulas (only element symbols, digits, parentheses and state symbols, e.g. CO2, CaCO3, Mg2SiO4, H2O(l)) become plain HTML with `<sub>` (text that flows, copies and stays small); anything with charges, arrows, `^`, bonds or other mhchem syntax becomes inline SVG via the ADR 0003 path (emit a Math element containing `\ce{...}` so `htmlmath.lua` converts it). `pu` always goes the SVG route.
- **Done when:** fixtures cover a formula (CaCO3, plain-HTML route), an ion (SO4^2-, SVG route), a reaction with an equilibrium arrow and a `pu` quantity; golden output matches in both formats; a malformed call produces a `scipub:` error naming the shortcode.

### T5 — `qty` and `num` shortcodes with Imperial conversion

- **Depends:** T3
- **Status:** done — `qty` and `num` with siunitx macro mapping, unbreakable HTML formatting, Imperial conversions across five unit families, and 4 fixtures; CI green on Windows and Ubuntu at `8a4cccb`.
- **Spec:** §5
- **Do:** `qty` and `num` emitting siunitx for LaTeX and formatted text (comma thousands separator, narrow no-break space before the unit) for HTML; `imp=` conversion from an explicit unit-pair table (length, mass, pressure, temperature, volume) with significant-figure handling; unit strings mapped to siunitx macros.
- **Done when:** fixtures cover each unit family, a temperature conversion (offset, not just scale), a value with `imp=` and one without, and percent and °C spacing; an unknown unit pair is an error naming the pair; HTML and LaTeX golden output match.

### T6 — Values file, schema and `val` shortcode

- **Depends:** T5
- **Status:** done — `_values.yml` (flat dotted keys, YAML-subset reader, `schema/values.schema.json`), `val` formatting like `qty`/`num`, CRLF-tolerant SHA-1 stale check, `scipub-values`/`scipub-values-root`, unused-entry warning via a post-quarto filter; 7 fixtures and 48 reader unit checks; CI green on Windows and Ubuntu at `c4847ef`.
- **Spec:** §6
- **Do:** `schema/values.schema.json`; Lua validation of `_values.yml` against the §6 fields; `val` shortcode reusing `qty`/`num` formatting (including `digits`/`sig`, `sign: always`, `imp`); stale-file check by `pandoc.utils.sha1` on the binary file content; record of which keys the document used, for T8 and the unused-values warning.
- **Done when:** fixtures show: a missing key fails the render; an entry missing `source.kind` fails with a message naming the key; a `file` source whose content changed fails as stale; the same file checked out with CRLF line endings is **not** reported stale; an unused entry produces a warning; each source kind renders correctly.

### T7 — Checks and warning summary

- **Depends:** T4, T5, T6
- **Status:** done — render checks and one warning summary, with 29 render fixtures and 48 YAML checks. CI green on Windows and Ubuntu at `90037b9`.
- **Spec:** §8
- **Do:** filters for the bare-number-with-unit warning (with `[…]{.literal}` suppression), hand-written citation warning, Unicode-in-body error for PDF, unknown citation key error; a single summary block of all `scipub:` warnings at the end of the render log.
- **Done when:** every row of SPEC §8 has a fixture that triggers it at the stated level and one that shows it suppressed or absent; a clean fixture produces no warnings.

### T8 — Provenance appendix

- **Depends:** T6
- **Status:** done — generated value and figure appendix in PDF and HTML, with shortcode and front-matter placement, manifest run keys and grouped figures; CI green on Windows and Ubuntu at `9ce6774`.
- **Spec:** §9
- **Do:** generated appendix listing each used value (key, displayed value, source kind, reference, section where used) and each figure (files plus `provenance:` attribute or a project-supplied manifest path); placement controlled by a `{{< provenance >}}` shortcode or a front-matter switch.
- **Done when:** the example's appendix lists exactly the values and figures the text uses, in both formats; a figure with a manifest entry shows its run keys; golden output matches.

### T9 — Complete example paper and README — CHECKPOINT 2

- **Depends:** T7, T8
- **Status:** done (approved by Steve via merge of PR #5, 2026-12-09) — example covers every shortcode and all four value source kinds. Windows and Ubuntu CI passed at `356428b`; Steve reviewed the rendered PDF and HTML.
- **Spec:** §14
- **Do:** extend `example/` so it uses every shortcode, at least one `val` of each source kind, a citation in both bracketed and narrative form, a figure, a table and an equation with `\ce{}`; README covering installation into a project with `quarto add`, the values-file format, and the checks, in under one page plus reference sections.
- **Done when:** SPEC §14 done conditions 1, 2, 4, 5 and 6 hold on both CI platforms; Steve has read the rendered example PDF and HTML.

## Checkpoint 3 — Zenodo release

### T10 — Zenodo deposit workflow (draft only) — CHECKPOINT 3

- **Depends:** T9
- **Status:** done (approved by Steve via merge of PR #6, 2026-12-09) — workflow, ADR 0004 and offline test done, CI green; host switched to production zenodo.org (Steve, 2026-12-09: Sandbox sign-in broken, zenodo-rdm#1250) and a dry run added; `paper-v0.1.0` made draft 25030795 on zenodo.org (run 48461485356): three files uploaded, Zenodo confirmed the PDF as default preview, no token in the log. Steve checked the draft. ADR 0004 approved by Steve. Kit released as `v0.1.0`.
- **Spec:** §10
- **Do:** reusable GitHub Actions workflow triggered by a `paper-v*` tag: render PDF and HTML with the pinned TinyTeX, build the source archive (`paper.qmd`, `_values.yml`, figures, bibliography), create a new **draft** version of the paper record on **sandbox.zenodo.org** with metadata from `paper/zenodo.yml` (title, ORCID authors, CC-BY-4.0, version, `isSupplementedBy` link to the code record). Use an existing maintained action or `curl`; record the choice in ADR 0004. Steve creates the Sandbox token secret.
- **Done when:** tagging the example produces a Sandbox draft with the PDF as the first file, the HTML and source archive attached, and correct metadata; the workflow never calls publish; no token appears in logs; ADR 0004 approved.

---

## Proposed (not scheduled)

- arXiv source bundle with clean-room pdfLaTeX test (SPEC §7.3) — v0.2.
- Adoption in e2.geothermal.seal: ADR in that repo, then migrating the Stage 0 preprint (SPEC §12). Done under e2's own rules, not from here.
- Write the concept DOI back into front matter automatically after first publication.
- Journal LaTeX classes (Elsevier, AGU) as additional formats.
- Plain-text copies of headings and the title that contain `qty`, `num` or `val`: PDF bookmarks (`\texorpdfstring` gets an empty second argument), `pdftitle` and the HTML `<title>` lose the number (T5 behaviour, found in the T6 review). Emit a plain-text form alongside the raw output.
- Unused-values warning ignores conditional content: a `val` used only inside `.content-visible when-format="html"` is reported as never used in the PDF render, because Quarto removes that content before the check runs (T6 review). A warning only, as SPEC §8 sets it.
- Unicode check outside the body: the title, abstract and bibliography entries are not checked, so a character pdfLaTeX cannot typeset there still fails with a raw LaTeX error (citeproc runs after every Lua filter; T7). `pandoc.utils.references` could supply the bibliography strings.
- Project-added Unicode mappings: a project that adds its own `\newunicodechar` through `include-in-header` still gets the Unicode error, because the check reads only the kit's preamble table (T7). A metadata list of extra allowed characters would fix it.
- Extend the hand-written citation heuristic to cover attribution phrases in captions, longer author lists, and narrative citations with locators or multiple years.
