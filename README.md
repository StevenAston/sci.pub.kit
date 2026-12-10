# sci.pub.kit

The `scipub` Quarto extension builds scientific papers as pdfLaTeX PDFs and
HTML pages. It adds chemistry and SI-unit shortcodes, traced values, and a
generated provenance appendix.

## Install and render

Use Quarto 1.11.x. For PDF, install TinyTeX once with
`quarto install tinytex`, then run `pixi run tex-deps` from the kit checkout
to install the packages in [tex-packages.txt](tex-packages.txt). For offline
HTML maths, have Node.js and npm available. The kit's Pixi environment
includes Node.js 26.

From your paper project, use Git and Quarto to install a copy of the extension.
These commands assume a sibling checkout named `sci.pub.kit` and install
release `v0.1.0`; use a later tag to update.

```sh
git -C ../sci.pub.kit archive --format=zip -o ../scipub.zip v0.1.0 _extensions/scipub
quarto add ../scipub.zip
npm ci --prefix _extensions/scipub/node --no-audit --no-fund
```

Run the npm step once per installation for HTML. Select the formats you need
in your project's `_quarto.yml`.

```yaml
format:
  scipub-pdf: default
  scipub-html: default
```

Run `quarto render paper.qmd`. To put styles and figures in a single HTML
file, set `embed-resources: true` under `scipub-html`. Commit the installed
extension and add `_extensions/scipub/node/node_modules/` to `.gitignore`. See the
[example paper](example/paper.qmd) for a complete document and the sections
below for the shortcodes, values file and checks.

## Chemistry in a paper

Use `ce` for chemistry and `pu` for physical units, in paragraphs or headings.

```markdown
The mineral is {{< ce CaCO3 >}}. The sulfate ion is {{< ce "SO4^2-" >}}.
The equilibrium is {{< ce "CO2 + H2O <=> H2CO3" >}} at {{< pu "25 MPa" >}}.
```

Give each shortcode one argument. A formula such as `CaCO3` can be unquoted.
Enclose expressions containing spaces or `=` in matching single or double
quotes. Write mhchem syntax directly inside the quotes, including `^`, arrows
and backslashes, as in `{{< ce 'O\bond{=}O' >}}`. A percent sign in
`{{< pu "12 %" >}}` is escaped for you. To print a shortcode as an example
in a Quarto paper, write `{{{< ce CaCO3 >}}}` with an extra pair of braces.

In HTML, simple formulas use selectable text with subscripts. Charges,
reactions, bonds and physical units use the offline maths renderer. In PDF,
`ce` uses mhchem and the kit supplies `\pu` using siunitx. Examples of unit
notation include `mm2`, `kJ*mol-1`, `kJ/mol` and `J // mol K` (a stacked fraction).

## Quantities and numbers

Use `qty` for numbers with units and `num` for bare numbers, in paragraphs or
headings.

```markdown
The stress is {{< qty 25 MPa >}} across {{< qty 2.5 km imp=ft >}} at
{{< qty 25 °C imp=°F >}}, with {{< qty 12 % >}} porosity and
{{< num 2032 >}} cells.
```

Give `qty` a number and a unit, plus optional `imp=<unit>` for a parenthetical
Imperial conversion across length, mass, pressure, temperature and volume.
Compound units such as `50 kJ/mol`, `1000 kg/m3` and quoted `"J/(mol K)"` map
to `siunitx` macros in PDF and unbreakable narrow no-break spaces in HTML.
Both `qty` and `num` group integer thousands from four digits with commas.

## Values from a values file

Numbers computed by the project come from `_values.yml` beside the paper,
written by the project's own script, and appear in the text through `val`:

```markdown
The illustrative activation energy is {{< val arrhenius.activation_energy >}}.
```

```yaml
arrhenius.activation_energy:
  value: 50
  unit: kJ/mol
  digits: 0
  source:
    kind: assumption
    ref: figures/make_arrhenius.py#Ea
  note: Illustrative activation energy used to generate the curve.
```

Keys are flat dotted names. Store the computed value at full precision and
set exactly one of `digits` (decimal places) and `sig` (significant figures).
Omit `unit` for dimensionless values. Add `sign: always` to show a plus sign
on positive values, or `imp: <unit>` for an Imperial conversion.
Each source has a `kind` (`run`, `registry`, `file` or `assumption`) and
a `ref`. See [the example values file](example/_values.yml) for all four kinds.

A `file` path is relative to the values file's folder, or to
`scipub-values-root: ..` (relative to the paper) for a repository root above
`paper/`. Its hash is the SHA-1
of the file with CRLF line endings converted to LF:
`hashlib.sha1(data.replace(b"\r\n", b"\n")).hexdigest()` in Python. The
render fails on a key the file lacks, an invalid entry or a stale `file`
source. It warns about entries the text never uses. `scipub-values: <path>`
in the metadata points at a values file elsewhere. The file must be block-style
YAML, as YAML libraries write by default. Flow style, anchors and duplicate keys
are errors. The JSON Schema is
[`schema/values.schema.json`](schema/values.schema.json).

## Provenance appendix

Put `{{< provenance >}}` on its own line where the appendix should appear,
or set `scipub-provenance: true` to append it to the paper. The appendix
lists each rendered `val` once with its displayed value, source, reference
and sections of use. Values in the title or abstract are listed as front
matter. The appendix also lists the files for each figure in the paper.

Attach run keys directly to a figure with
`{#fig-example provenance="run-a, run-b"}`, or set `scipub-figure-manifest:`
to a JSON file relative to the paper. Its `figures` array contains entries
with a `figure_id`, a `run_keys` array and optional file fields like
`pdf_path` and `svg_path`. The `figure_id` may include the `fig-` prefix.
The appendix combines run keys from the attribute and manifest when both
are present. [Example manifest](example/figure-provenance.json)

## Checks

Every render checks the text (SPEC §8). Warnings do not stop the render; they
are listed together in one block after the filters run, before LaTeX starts:

```
(W) scipub: 2 warnings in paper.qmd:
  scipub: paper.qmd: bare number with unit: 25 MPa; use qty or val, or mark it [25 MPa]{.literal}
  scipub: paper.qmd: hand-written citation: (Gislason and Oelkers, 2003); cite with [@key] from the bibliography
```

- **Bare number with unit** (warning): a number followed by a unit that `qty`
  accepts, outside `qty` and `val`. The message includes any sign and
  scientific exponent written with `e` or `E`. Units that are also words or labels
  (`a`, `d`, `l`, `in`, `pm`, and `A`, `C`, `D`, `F`, `H`, `S`, `T`) are not
  reported, and without a space only `%` and `°` units count. Keep one
  instance as typed with `[25 MPa]{.literal}`.
- **Hand-written citation** (warning): "(Smith et al., 2016)", "(Smith and
  Jones 2016; Lee, 2018)", "Smith et al. (2016)", "Smith and Jones (2016)".
  A single surname before a year in parentheses, "Smith (2016)", is not
  reported, since place names look the same. `.literal` suppresses this too.
- **Unicode** (error, PDF only): a character in text or code that pdfLaTeX
  cannot typeset, that is, neither native to pdfLaTeX (accented Latin letters,
  °, µ, ±, ×, dashes, quotes) nor in the preamble table (common Greek letters, subscript and
  superscript digits, ≈, ≤, ≥ and others). The check accounts for the uppercase
  section style and for the spaces that pdfLaTeX cannot typeset in fenced code.
  Maths is left to LaTeX.
- **Unknown citation key** (error): a `[@key]` missing from the bibliography,
  including citations in the abstract and other metadata.
- Missing `val` key, stale `file` source and unused values: see above.
  Unknown Imperial pair: see `qty`.

## Zenodo release

A `paper-v*` tag can render the paper and create a **draft** on Zenodo,
with the PDF as the first file and the HTML page and a source archive
attached (ADR 0004). The workflow never publishes: review the draft on
Zenodo and publish it there yourself. `zenodo: production` deposits on
zenodo.org; the default, `sandbox`, uses sandbox.zenodo.org.

1. Create a personal access token on that Zenodo (scopes `deposit:write`
   and `deposit:actions`) and store it as the repository secret
   `ZENODO_TOKEN`.
2. Put a `zenodo.yml` beside the paper (see [example/zenodo.yml](example/zenodo.yml)):
   title, description, creators with ORCID and affiliation, licence,
   keywords and related identifiers.
3. Call the reusable workflow from `.github/workflows/paper-release.yml`:

```yaml
on:
  push:
    tags: ["paper-v*"]
jobs:
  deposit:
    uses: StevenAston/sci.pub.kit/.github/workflows/zenodo-deposit.yml@v0.1.0
    with:
      paper-dir: paper
      tex-packages: tex-packages.txt   # copy of the kit's list; required
      zenodo: production               # or sandbox (the default)
    secrets:
      zenodo-token: ${{ secrets.ZENODO_TOKEN }}
```

4. Tag and push: `git tag paper-v0.1.0 && git push origin paper-v0.1.0`.
   The job summary links to the draft.

The version comes from the tag. Until a version is published, each tag makes
a separate draft. After you publish the first one, add its record id to
`zenodo.yml` as `record: <id>`, and later tags make new-version drafts of it.
The project needs a pixi environment with Quarto (and Node.js for HTML).

To check the render and the request bodies without touching Zenodo, pass
`dry-run: true` (for example from a `workflow_dispatch` input, as this
repository's `paper-release.yml` does). The files and request bodies are
uploaded as the `zenodo-dry-run` artifact, and no token is needed.

## Development

```
pixi install
pixi run quarto-version
```

## Licence

MIT. See `LICENSE`.
