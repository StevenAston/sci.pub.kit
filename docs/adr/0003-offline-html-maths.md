# ADR 0003 — Offline maths in HTML

- **Status:** Accepted (Steve, 2026-12-08)
- **Date:** 2026-12-08
- **Task:** T3c
- **Owner:** Steven Aston

## Context

`scipub-html` currently loads MathJax 4 from `cdn.jsdelivr.net`, so the page shows raw TeX without a network connection, and the copy archived on Zenodo depends on a CDN staying up. Steve decided (2026-12-08) to render maths to images at build time and accepted that this needs Node.

Findings from a prototype on Linux (2026-12-08):

- **Node** 26.14 is on conda-forge (`nodejs`) and installs through pixi; npm 11 comes with it.
- **MathJax 4.1.3** from npm (`mathjax`, which pulls in `@mathjax/mathjax-newcm-font`) converts TeX to SVG under Node with `tex2svgPromise`. mhchem additionally needs `@mathjax/mathjax-mhchem-font-extension`. Together they take about 70 MB in `node_modules`, almost all of it font data.
- Three of the example's formulas (an inline one, `Eq. 2` with `\tag{2}`, and the mhchem reaction with `\tag{3}`) converted in 0.3 s with no MathJax errors. Rendered in a headless browser **with the network disabled**, all three display correctly, with tags right-aligned. MathJax's default font is New Computer Modern, matching the PDF.
- `svg: {fontCache: 'local'}` makes each SVG self-contained; one stylesheet of about 6 kB serves the whole page.

## Candidates evaluated

| | A. MathJax 4 under Node, inline SVG | B. Ship MathJax 4 and fonts with the page | C. Native MathML (Pandoc `--mathml`) | D. KaTeX under Node | E. Keep the CDN |
| --- | --- | --- | --- | --- | --- |
| Works offline / archived | Yes | Yes | Yes | Only if KaTeX's web fonts are shipped too | No |
| JavaScript in the page | None | Yes, several MB | None | None | Yes |
| `\ce` / `\pu` | Yes (mhchem) | Yes | **No**: Pandoc's converter does not know mhchem | Yes (extension) | Yes |
| Equation numbers (`\tag`) | Yes | Yes | Partly | Yes | Yes |
| Same look as the PDF | Close (New Computer Modern) | Close | Depends on browser fonts | Close | Close |
| Build needs | Node + 70 MB npm install per project | Nothing extra at build; large deposit | Nothing | Node + fonts | Nothing |

## Decision

**A.**

1. **Where it runs:** a Lua filter in the extension (`filters/htmlmath.lua`, `at: post-render`, HTML formats only) collects every math element in the document, sends them to Node in **one** call (`pandoc.pipe`) as JSON, and replaces each with the returned inline SVG. `scipub-html` switches to `html-math-method: plain`, so no MathJax script is added to the page.
2. **The Node side:** `_extensions/scipub/node/tex2svg.mjs`, with `package.json` and `package-lock.json` pinning `mathjax` and `@mathjax/mathjax-mhchem-font-extension` to 4.1.3. Configuration: TeX input with mhchem, SVG output, New Computer Modern font, `fontCache: 'local'`. The stylesheet goes into the page head once.
3. **Installing it:** `node_modules` is **not** shipped. `quarto add` would otherwise copy 70 MB into every project. Each project runs a one-off setup, `pixi run scipub-math-setup`, which runs `npm ci` in `_extensions/scipub/node/`. The kit's own repository and CI do the same, and CI caches it. `nodejs` joins each project's pixi environment.
4. **When it is missing:** if Node or the npm packages are not found, the HTML render **fails** with a `scipub:` error naming the setup command. No silent fall-back to the CDN. A project that really wants the CDN sets `scipub-html-math: cdn` in the front matter, which leaves MathJax as it is today.
5. **Accessibility:** each SVG gets `role="img"` and an `aria-label` carrying the TeX source.
6. **The PDF is untouched.** Node is needed only to build HTML.
7. **AGENTS.md rule 1** becomes: no Python, R or Node in `_extensions/` **except** the Node script and lock files for this step, which run only through the Lua filter above.

## Consequences

- HTML pages work offline and in the Zenodo archive, with no JavaScript for maths. Each formula is fixed at build time: no zoom menu or copy-as-TeX, though the `aria-label` keeps the source.
- Every project that builds HTML needs Node and a 70 MB one-off install. PDF-only projects need neither.
- MathJax versions are pinned by the lock file; upgrading is a deliberate change with goldens re-checked.
- **Verified on Linux (2026-12-08):** SVG output is identical between runs (goldens pass on a second run); equation anchors `eq-*` and the cross-reference links to them survive; the example page renders every formula in a headless browser with networking off and makes no network requests.
- **Unverified until the first Windows CI run:** that `pandoc.pipe` finds `node` through pixi on Windows, and the `set "VAR=..." &&` prefix the test runner uses there.
