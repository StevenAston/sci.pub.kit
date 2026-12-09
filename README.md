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

## Development

```
pixi install
pixi run quarto-version
```

## Licence

MIT. See `LICENSE`.
