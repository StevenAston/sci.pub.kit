# sci.pub.kit — Specification

**Version:** 0.2 draft, 2026-12-08 · **Owner:** Steven Aston · **Status:** all §13 questions decided 2026-12-08; awaiting Steve's approval before any build work.

This file is the source of truth for scope, design and done conditions. First consumer: `e2.geothermal.seal` (Stage 0 preprint).

---

## 1. Purpose

A reusable Quarto extension that turns a project's Markdown paper, figures, references and computed results into:

1. a PDF built with **pdfLaTeX**, and
2. a standalone **HTML** page,

and deposits them on **Zenodo** as a versioned preprint with a DOI. An **arXiv source bundle** is a later addition (v0.2); the pdfLaTeX choice keeps that door open. Every number in the text should trace back to a run, a registry entry or a file, as the code already does in Steve's projects.

## 2. Decisions already made

| Question | Decision | Note |
| --- | --- | --- |
| Toolchain | Quarto (Pandoc underneath) | Projects already write Pandoc Markdown |
| Where it lives | Separate repo, installed per project with `quarto add` | Shared by e2.geothermal.seal and later projects |
| Venues | **Zenodo first**; arXiv later (v0.2) | No journal class for now; one can be added later as an extra format |
| LaTeX engine | pdfLaTeX | Zenodo accepts any PDF, but arXiv documents only `pdflatex` (XeLaTeX announced Nov 2025, not confirmed live; LuaLaTeX unsupported). The shortcodes are needed for HTML anyway, so pdfLaTeX costs little now and avoids a rewrite later |
| TeX distribution | TinyTeX | Installed and managed by Quarto (`quarto install tinytex`); missing LaTeX packages are fetched on first use |
| Citation style | Numeric by default, switchable | CSL makes the switch a one-line change in `_quarto.yml`; author–date ships as the alternative |
| Licence | MIT | Matches e2's code licence |
| Format prefix | `scipub-` | `scipub-pdf`, `scipub-html` |
| Word / docx | Out of scope | Lets the shortcode fallbacks stay simple |
| Bibliography source | CSL-JSON, one file per project | e2 already has `data/bib/references.json` |
| Bibliography rendering | Pandoc citeproc, references written into the `.tex` | arXiv never has to run BibTeX/Biber; no `.bbl` version mismatch |
| Bare-number check | **Warning**, never an error | Methods text has legitimate literals (sweep settings, section numbers) |
| Spelling and units | Canadian English; SI, with Imperial in parentheses where it helps a reader | Same rule as the consuming projects |

## 3. Scope

**In scope (v0.1)**

- Output formats `scipub-pdf` and `scipub-html`.
- Shortcodes for chemistry, quantities and project values (§5).
- A values-file convention and schema (§6), and a generated provenance appendix (§9).
- Pre-render checks (§8).
- A reusable GitHub Actions workflow that deposits tagged releases on Zenodo (§10).
- A minimal example paper inside the repo that exercises every feature and doubles as the test fixture.

**Out of scope (v0.1)**

- Word, EPUB, Typst and journal-specific LaTeX classes.
- Running the project's analysis. The kit reads results the project has already written; it never runs simulations.
- Executable code cells (Jupyter/knitr). Values arrive through the values file instead, so rendering needs no kernel.
- Slides and posters.
- The arXiv bundle (§7.3) — planned for v0.2.

## 4. Architecture

### 4.1 Repository layout

```
sci.pub.kit/
  _extensions/scipub/        # what `quarto add` installs
    _extension.yml           # declares formats, filters, shortcodes
    shortcodes/              # Lua: ce, pu, qty, num, val
    filters/                 # Lua: bare-number check, provenance appendix, unicode check
    latex/preamble.tex       # mhchem, siunitx, newunicodechar table, hyperref settings
    html/mathjax.html        # MathJax config that loads mhchem
    csl/                     # default CSL style
  schema/values.schema.json  # JSON Schema for the values file (§6)
  tools/                     # v0.2: arXiv packaging + clean-room pdflatex test (§7.3)
  example/                   # example paper, also the test fixture
  .github/workflows/         # reusable Zenodo deposit workflow (§10)
  SPEC.md  AGENTS.md  README.md  CHANGELOG.md  LICENSE
```

Folder names are a proposal. Everything in `_extensions/` is Lua, YAML, TeX or HTML; there is no Python.

### 4.2 How a project uses it

```
<project>/paper/
  paper.qmd                  # the text (was docs/preprint/*.md)
  _quarto.yml                # format: scipub-pdf / scipub-html; points at bib + values
  _values.yml                # written by the project's own pixi task, never by hand
  figures/                   # PDF (for LaTeX) and SVG (for HTML) per figure
  _extensions/scipub/        # vendored by `quarto add`, version pinned
```

The project owns how `_values.yml` is produced. The kit only defines the format and checks it.

## 5. Authoring syntax

| Shortcode | Purpose | LaTeX (pdfLaTeX) | HTML |
| --- | --- | --- | --- |
| `{{< ce "CaCO3" >}}` | Chemical formula or equation | `\ce{CaCO3}` (mhchem v4) | Simple formulas use text with `<sub>`. Other mhchem expressions use the §7.2 maths renderer. |
| `{{< pu "25 MPa" >}}` | mhchem physical unit | `\pu{25 MPa}` (kit macro using siunitx) | §7.2 maths renderer with `\pu{}` |
| `{{< qty 25 MPa >}}` | Number with SI unit | `\qty{25}{\mega\pascal}` (siunitx) | `25 MPa` with a narrow no-break space |
| `{{< qty 2.5 km imp=ft >}}` | SI with Imperial in parentheses | `\qty{2.5}{\kilo\metre} (\qty{8200}{\foot})` | `2.5 km (8,200 ft)` |
| `{{< num 2032 >}}` | Bare number, house formatting | `\num{2032}` | `2,032` |
| `{{< val stage0.bof.gain_uncal >}}` | Value from `_values.yml` | per the entry's unit, as `qty` / `num` | same |

Rules:

- **Chemistry is written only through `ce`/`pu`.** Raw Unicode subscripts (CO₂) in body text trigger the Unicode check (§8). Headings and the title may keep Unicode; they are mapped through the preamble table.
- **Display equations** stay ordinary `$$…$$` LaTeX, and may use `\ce{}` inside, since both outputs understand it.
- **Citations** use `[@key]` with keys from the CSL-JSON file. Hand-written "(Author, Year)" is reported by the checks.
- **Cross-references** use Quarto's `@fig-…`, `@tbl-…`, `@eq-…`, `@sec-…`. Figure and table numbers are never typed by hand.
- **Number formatting:** thousands separator a comma in HTML and siunitx `group-separator={,}` in LaTeX; decimal point a full stop; a space between number and unit, including before `%` and `°C`, to match the existing e2 text.
- **Imperial conversions** come from a small, explicit table of unit pairs shipped in the extension (length, mass, pressure, temperature, volume). An unknown pair is an error, not a guess.

## 6. Values file (`_values.yml`)

One entry per value used in the text. A dotted path names the entry (`stage0.bof.gain_uncal`).

| Field | Required | Meaning |
| --- | --- | --- |
| `value` | yes | Number as computed, full precision |
| `unit` | no | SI unit string (siunitx-compatible), or omitted for dimensionless |
| `digits` / `sig` | one of | Decimal places or significant figures for display |
| `sign` | no | `always` to print `+` on positive values (e.g. volume gain) |
| `imp` | no | Imperial unit for a parenthetical conversion |
| `source.kind` | yes | `run`, `registry`, `file` or `assumption` |
| `source.ref` | yes | Run key, registry path, or file path with column/row locator (`path#locator`, resolved as below) |
| `source.hash` | for `file` | SHA-1 of the source file at generation time (change detection, not security; matches `pandoc.utils.sha1`) |
| `note` | no | Free text for the provenance appendix |

- **Keys** are flat: each top-level key is the full dotted name (`stage0.bof.gain_uncal:`), not a nested mapping.
- **Location:** `_values.yml` beside the document, or the path in `scipub-values:` (metadata or `_quarto.yml`), relative to the document.
- **`file` refs** are `path#locator`. The path is relative to the folder named by `scipub-values-root:` (relative to the document, so `..` for a repository root above `paper/`), or by default to the values file's folder. There is no search for `.git`, so a checkout, a test copy and a source archive resolve refs the same way. The locator after `#` is free text for readers and the appendix.
- **Hash rule:** `source.hash` is the SHA-1 of the file's bytes with CRLF converted to LF (Python: `hashlib.sha1(data.replace(b"\r\n", b"\n"))`). With that rule a CRLF checkout is never reported stale. The raw-byte SHA-1 is also accepted, but only matches on a checkout with the same line endings as the one that was hashed.
- **YAML subset:** the kit reads the file with its own reader (`lib/yaml.lua`), not Pandoc's Markdown metadata reader, so strings arrive verbatim. It accepts what YAML libraries write by default: block mappings; plain, single- and double-quoted scalars, including ones wrapped over several lines; `|` and `>` block scalars; comments; one optional `---`. Flow style (`{…}`, `[…]`), sequences, anchors, aliases, tags, quoted keys, a second document and duplicate keys are errors naming the line. `digits` and `sig` must be unquoted integers.
- `val` cannot be used inside maths, code or attributes; the render fails rather than drop the number.
- The schema is published as JSON Schema so any language can produce and check the file.
- `assumption` mirrors e2's registry rule: unsourced values are allowed but labelled as such in the appendix.
- The render fails if the text calls `val` for a key that is missing, or if a `file` source's current hash no longer matches (stale values). It warns about entries the text never uses.

## 7. Outputs

### 7.1 PDF (`scipub-pdf`)

- Engine `pdflatex`; `keep-tex: true` always.
- Preamble: `mhchem` (version 4), `siunitx`, `newunicodechar` table for common scientific Unicode (°, ±, µ, ×, –, subscript and superscript digits, þ ð æ for occasional historical forms), `hyperref` loaded with options arXiv will not clash with.
- Figures as PDF, referenced by relative path. SVG is never sent to LaTeX.
- House style after the AASTeX 6.31 two-column look (T3b): two columns by default (one-column option), Computer Modern, US Letter, "Draft version ‹date›" running header, small-capital author names with ORCID icons, centred capitalised section headings, "Figure 1." captions, muted-blue links. Built on Quarto's template and our preamble, not on the AASTeX/REVTeX classes. Citations stay numeric.

### 7.2 HTML (`scipub-html`)

- Single page in Quarto's default HTML style (not restyled), with SVG figures. Maths is rendered to inline SVG at build time (T3c, ADR 0003) so the page works offline; until then MathJax 4 from a CDN, which loads mhchem on demand.
- Front matter shows version, DOI (once minted), ORCID and licence lines.

### 7.3 arXiv bundle (v0.2)

- Collects the kept `.tex`, figure PDFs and any local `.sty`/`.cls` into a flat folder and zip, with relative paths only.
- Writes a `00README` (JSON or YAML, per arXiv's current format) naming the top-level file and `pdflatex`.
- **Clean-room test:** compiles the bundle with `pdflatex` in an empty directory, with no access to the project tree, and fails if it does not build. The target TeX Live year is recorded in the bundle (arXiv offers 2023 and 2025 at the time of writing).
- Strips comments by default, because arXiv publishes the source.

## 8. Checks (run before every render)

| Check | Level | What it does |
| --- | --- | --- |
| Bare number with unit | warning | A number followed by an SI or Imperial unit outside `qty`/`val`. Suppress per instance with `[…]{.literal}`. |
| Hand-written citation | warning | Patterns like "(Smith et al., 2016)" in body text |
| Unicode in body | error for PDF | Non-ASCII characters not covered by the preamble table |
| Missing `val` key | error | §6 |
| Stale `file` source | error | §6 |
| Unknown citation key | error | Citeproc would otherwise print `?` |
| Unknown Imperial pair | error | §5 |
| Unused values | warning | §6 |

Warnings are listed in one block at the end of the render log, with file and line where Quarto exposes them.

- **Where the block appears:** the summary filter runs last among the Lua filters, so the block comes after Quarto's and Pandoc's filter output but before citeproc's own messages and the LaTeX run; nothing inside the extension runs later. Quarto exposes no source lines to filters, so messages name the file and quote the text.
- **Errors stop the render before the summary,** so warnings collected up to that point are not printed.
- **Bare number with unit:** a number, then a space (ordinary, no-break, narrow no-break or thin) and a symbol `qty` accepts. Symbols that are also words or labels (`a`, `d`, `l`, `in`, `pm`, `A`, `C`, `D`, `F`, `H`, `S`, `T`) are not reported. Without a space, only `%` and `°` units count. Digits inside words and formulas (H2O, v1.2) are skipped. Text inside maths, code, citations, shortcode output and `.literal` spans is not checked.
- **Hand-written citation:** parenthetical author–year ("(Smith et al., 2016)", "(Smith and Jones 2016; Lee, 2018)", "(see Smith, 2016a, p. 4)") and narrative forms with "et al.", "and" or "&" ("Smith et al. (2016)"). A single surname before a parenthesised year is not reported, since place names look the same. Months, "Figure", "Table" and similar labels before a year are not authors.
- **Unicode in body:** applies to text, headings, inline code and code blocks; maths is left to LaTeX. The allowed set is the `\newunicodechar` table, read from `latex/preamble.tex` at render time, plus the characters pdfLaTeX typesets natively with T1 fontenc and lmodern, measured with TinyTeX through Pandoc's LaTeX writer (fixture `checks-unicode-allowed` compiles all of them). Since Unicode subscript digits are in the table, CO₂ typed in body text passes this check (§5's "trigger the Unicode check" is not implemented); write chemistry with `ce` anyway. The title, abstract and bibliography are not checked.
- The bare-number diagnostic keeps signs and `e` or `E` exponents. The citation heuristic recognises common surname particles such as “van” and “de”. Each implicit figure caption is checked once.
- The Unicode check accounts for the house style's uppercase section headings and for zero-width and narrow no-break spaces in fenced code.
- **Unknown citation key:** citation keys in the body and metadata are compared with the entries `pandoc.utils.references` reads from `bibliography` and `references`. The `nocite: '@*'` wildcard is allowed. All unknown keys are reported in one error.

## 9. Provenance appendix

Generated, not hand-written. For each `val` used in the text it lists the key, the displayed value, the source kind and reference, and the section where it appears. For each figure it lists the files plus any run keys supplied in a per-figure `provenance:` attribute or a project figure manifest. In e2 that manifest is `reports/stage0_figure_manifests.json`. It replaces e2's current manual "source of the headline numbers" table.

- Place the appendix with a standalone `{{< provenance >}}` shortcode, or append it with `scipub-provenance: true` in the front matter. An explicit placement takes precedence.
- Values are listed in order of first use, with the sections of use and the optional note from `_values.yml`. Figures are listed in document order. Figure groups include the files and run keys of their panels.
- The `provenance` figure attribute takes comma-separated run keys. `scipub-figure-manifest` names a JSON file relative to the paper. Entries in its `figures` array use `figure_id` (with an optional `fig-` prefix), `run_keys` and optional file fields ending in `_path`. The appendix lists matching entries for figures in the render and keeps the manifest's file paths as written.

## 10. Release flow (Zenodo)

Zenodo's GitHub webhook integration archives only the repository snapshot; files attached to a GitHub release are **not** included (zenodo/zenodo#1235). So the paper cannot rely on the webhook alone.

**Two records per project:**

| Record | Zenodo type | Contents | How it is made |
| --- | --- | --- | --- |
| Paper | Publication → Preprint | PDF (primary file), HTML page, `paper.qmd` + `_values.yml` source archive | Zenodo REST API from CI (§10.1) |
| Code | Software | Repository snapshot | Existing webhook integration and `.zenodo.json` |

The paper record's metadata links to the code record (`isSupplementedBy`) and the code record links back, so a reader of either finds the other.

### 10.1 Paper deposit

1. Tag `paper-vX.Y.Z` in the consuming project.
2. The reusable workflow renders PDF and HTML on Ubuntu with TinyTeX.
3. It creates a **new version** of the paper record through the Zenodo API, uploads the files, sets metadata from a `paper/zenodo.yml` (title, authors with ORCID, licence CC-BY-4.0, related identifiers, version), and stops at **draft**.
4. Steve reviews the draft on zenodo.org and presses Publish. Publishing a DOI cannot be undone, so the workflow never publishes on its own.
5. The concept DOI (all versions) goes in the paper's front matter once and never changes; the version DOI is shown on the release.

Step 3 uses an existing, maintained upload action or a short `curl` script in the workflow, not Lua or Python in the kit. First run goes to the **Zenodo Sandbox** (sandbox.zenodo.org). *Changed 2026-12-09 (Steve):* the Sandbox cannot be signed into ([zenodo-rdm#1250](https://github.com/zenodo/zenodo-rdm/issues/1250)), so drafts go to production zenodo.org, still never published by the workflow.

Implementation (T10, ADR 0004): `.github/workflows/zenodo-deposit.yml`, a reusable workflow with a `curl` and `jq` script on Zenodo's InvenioRDM API. `zenodo.yml` sits beside the paper. A draft can only be versioned once a version is published, so until then each tag makes a separate draft; after the first publication, `record: <id>` in `zenodo.yml` makes later tags new-version drafts of that record. The `zenodo` input picks the Sandbox or production host, the script accepts only that host's API address, refuses any publish call, and `dry-run` builds everything without calling Zenodo; Zenodo does not enforce token scopes, so a scope-limited token is not relied on.

## 11. Dependencies and environment

- **Quarto** through pixi (conda-forge). Not yet verified that the conda-forge package exists for `win-64` and `linux-64`; checking that is the first task.
- **TeX:** TinyTeX via Quarto. For reproducible releases CI pins the TinyTeX release used; locally it updates as Quarto installs packages.
- **Lua** for shortcodes and filters, since it runs inside Quarto with no extra dependency.
- **Python:** not required. Values-file checks are hand-written in Lua against the published JSON Schema; stale-file detection uses `pandoc.utils.sha1`.
- CI on Windows and Ubuntu, matching e2.

## 12. Adoption in e2.geothermal.seal

Done in that repo under its own rules, not from here:

1. An ADR proposing the dependency (AGENTS.md rule 5), referencing this spec.
2. A task to move `docs/preprint/stage0-preprint.md` to `paper/paper.qmd`, convert citations to `[@key]`, chemistry to `ce`, and quantities to `qty`/`val`.
3. A pixi task that writes `paper/_values.yml` from `reports/*.csv` and the registry.
4. Matplotlib figures also saved as PDF.
5. Reconcile the hand-written reference list with `references.json`; the two may have drifted.

The current preprint has about 61 number-plus-unit occurrences, so the warning count on the first render will be large. That is expected.

## 13. Open questions

1. ~~TeX distribution~~ — TinyTeX (decided 2026-12-08).
2. ~~Pure Lua or a Python helper~~ — pure Lua inside the extension; the Zenodo deposit uses an existing action or `curl` in CI, so the kit has no Python requirement (decided 2026-12-08).
3. ~~CSL style~~ — numeric default, author–date available (decided 2026-12-08).
4. ~~Licence~~ — MIT (decided 2026-12-08).
5. ~~Format prefix~~ — `scipub-` (decided 2026-12-08).
6. ~~Separate paper record~~ — two Zenodo records per project: paper as Preprint with the PDF as the primary file, code as Software, cross-linked (decided 2026-12-08). Reason: readers should open the paper directly, not download a zip.

## 14. Done conditions for v0.1

- `quarto render example/` produces PDF and HTML on Windows and Ubuntu CI.
- The example uses every shortcode, at least one `val` of each source kind, a citation, a figure, a table and an equation with `\ce{}`.
- The release workflow deposits the example as a **draft** new version on Zenodo (production since 2026-12-09, see §10.1), with PDF, HTML and source archive attached and correct metadata.
- Each check in §8 has a fixture that triggers it, and the render reports it at the stated level.
- The provenance appendix of the example lists every value and figure used.
- README explains installation into a project in under one page.
