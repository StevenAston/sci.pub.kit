# ADR 0001 — Quarto and TinyTeX toolchain

- **Status:** Accepted (Steve, 2026-12-08)
- **Date:** 2026-12-08
- **Task:** T2
- **Owner:** Steven Aston

## Context

SPEC §2 and §11 fix Quarto, pdfLaTeX and TinyTeX. This ADR pins versions and says how CI gets a TeX installation that renders without fetching packages half-way through a build (AGENTS.md pitfalls).

Findings from trials on Linux (2026-12-08, Quarto 1.11.9):

- **Quarto** 1.11.9 is on conda-forge for `win-64` and `linux-64` and bundles Pandoc 3.10. Verified installed and run on Windows (Steve) and Linux.
- **`quarto install tinytex`** has no version option. It installs the latest TinyTeX release (v2026.12.04 on the day of testing: TeX Live 2026, pdfTeX 1.40.29) in about 36 s and sets the package repository to `https://tlnet.yihui.org`.
- A pdfLaTeX render loading `mhchem` (v4), `siunitx` and `newunicodechar` fetched only `newunicodechar` on first use with **Quarto's** TinyTeX (`quarto install tinytex`, about 323 packages).
- **Correction (2026-12-08, from the first CI run):** the official install scripts used in CI install the smaller **TinyTeX-1** bundle (about 121 packages). On that, Quarto's default PDF template also needs `koma-script` (the `scrartcl` class) and `caption`, and `mhchem` and `siunitx` are missing too. All five are now in `tex-packages.txt`; verified on a fresh TinyTeX-1 v2026.12.04 with `latex-auto-install: false`. Keeping the small bundle in CI is deliberate: it makes `tex-packages.txt` the complete list of what the kit depends on, rather than relying on whatever a larger bundle happens to include.
- TinyTeX publishes dated releases at <https://github.com/rstudio/tinytex-releases/releases>.

## Candidates evaluated

| | A. `quarto install tinytex` everywhere | B. Pinned TinyTeX release in CI, `quarto install tinytex` locally | C. Full TeX Live image in CI |
| --- | --- | --- | --- |
| Reproducible CI | No: changes whenever TinyTeX releases | Yes, until the TeX Live year rolls over | Yes |
| Install time in CI | ~40 s | ~40 s (download + extract), cacheable | Several minutes, ~4 GB |
| Windows CI | Yes | Yes (zip release) | Awkward |
| Matches what Steve uses locally | Exactly | Same TeX Live year | No |
| Effort | None | One workflow step + a version variable | High |

## Decision

**B.**

1. **Quarto:** `quarto = "1.11.*"` in `pixi.toml`, exact build locked in `pixi.lock`. Raising the minor version is a deliberate change with golden files re-checked.
2. **TinyTeX, local:** `pixi run quarto install tinytex` once per machine.
3. **TinyTeX, CI:** the official TinyTeX install scripts (`install-bin-unix.sh`, `install-bin-windows.ps1`) with the workflow variable `TINYTEX_VERSION: "2026.12.04"`, which both scripts honour. They install to the same place `quarto install tinytex` does, so Quarto finds it. No cache for now (install takes under a minute).
4. **Preinstalled packages:** a committed `tex-packages.txt` (one package per line), installed with `tlmgr install` in CI before any render. It starts with `newunicodechar`; each task that needs another package adds it there.
5. **No network fetch during a test render:** the test runner passes `latex-auto-install: false`. Verified: a missing package then fails with "missing packages (automatic installed disabled)" and `File 'chemfig.sty' not found`, instead of being fetched.
6. **Golden files compare `.tex` and HTML, not PDF** (AGENTS.md rule 9), so small package updates inside one TeX Live year don't break tests.

## Consequences

- When TeX Live moves to 2027, `tlmgr` will refuse the 2026 binaries against the 2027 repository. Raising `TINYTEX_VERSION` then becomes a deliberate task, and CI failing at that point is the intended signal.
- arXiv offers TeX Live 2023 and 2025 (SPEC §7.3); TinyTeX is on 2026. This matters only for the v0.2 arXiv bundle, whose clean-room test will need its own TeX Live year.
- **Unverified until first Windows CI run:** the Windows install path (`%APPDATA%\TinyTeX\bin\windows`) and that Quarto finds it there.
