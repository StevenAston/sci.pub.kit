# sci.pub.kit

A Quarto extension (`scipub`) for scientific papers: pdfLaTeX PDF and HTML output, chemistry (`mhchem`) and SI-unit (`siunitx`) shortcodes, numbers traced to their source through a values file, a generated provenance appendix, and a Zenodo deposit workflow.

**Status:** under construction. The example renders to PDF and HTML. See `SPEC.md` for the design and `TASKS.md` for progress.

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
The volume gain is {{< val stage0.bof.gain >}}.
```

```yaml
stage0.bof.gain:
  value: 0.0123456        # full precision
  unit: "%"               # optional; omit for a dimensionless value
  digits: 2               # or sig: 3 (exactly one)
  sign: always            # optional: print + on positive values
  source:
    kind: file            # run, registry, file or assumption
    ref: reports/stage0_summary.csv#row=bof,col=gain
    hash: 3f2a…           # file only: SHA-1 of the file, CRLF read as LF
  note: Calibrated against run 12.
```

Keys are flat dotted names. `imp: <unit>` adds an Imperial conversion as in
`qty`. A `file` path is relative to the values file's folder, or to
`scipub-values-root: ..` (relative to the paper) for a repository root above
`paper/`. Its hash is the SHA-1
of the file with CRLF line endings converted to LF:
`hashlib.sha1(data.replace(b"\r\n", b"\n")).hexdigest()` in Python. The
render fails on a key the file lacks, an invalid entry or a stale `file`
source. It warns about entries the text never uses. `scipub-values: <path>`
in the metadata points at a values file elsewhere. The file must be block-style
YAML, as YAML libraries write by default. Flow style, anchors and duplicate keys
are errors. The JSON Schema is
`schema/values.schema.json`.

## Development

```
pixi install
pixi run quarto-version
```

## Licence

MIT. See `LICENSE`.
