# AGENTS.md — sci.pub.kit

A Quarto extension (`scipub`) that renders a project's Markdown paper to a pdfLaTeX PDF and an HTML page, with chemistry and unit shortcodes, values traced to their source, a generated provenance appendix, and a Zenodo deposit workflow. Everything shipped in `_extensions/` is Lua, YAML, TeX or HTML.

- `SPEC.md` is the source of truth for scope, design and done conditions.
- `TASKS.md` is the task board.

## Commands

Kept accurate by every task.

- Install: `pixi install` (Quarto 1.11.x from conda-forge, `win-64` and `linux-64`)
- Quarto version check: `pixi run quarto-version`
- TinyTeX (once per machine): `pixi run quarto install tinytex`. CI pins the release in `TINYTEX_VERSION` (ADR 0001).
- Extra LaTeX packages: list them in `tex-packages.txt`, one per line, no comments, then `pixi run tex-deps` (locally once after installing TinyTeX, and in CI). Tests run with `latex-auto-install: false`, so a package missing from the list fails the PDF test.
- MathJax for offline HTML maths (once per checkout, ADR 0003): `pixi run scipub-math-setup` (`npm ci` into `_extensions/scipub/node/node_modules`, gitignored). Without it, HTML renders fail with a `scipub:` error.
- Render the example: `pixi run example` (output in `example/_output/`, ignored). The repository root is a Quarto project (`_quarto.yml`) only so the example finds `_extensions/`.
- Test: `pixi run test` (unit tests for the values-file YAML reader in `tests/yaml_subset.lua`, then the golden-file runner, ADR 0002); `pixi run test-update` rewrites golden files: review every golden change in the pull request.
- Zenodo deposit script, offline: `pixi run test-zenodo` (needs bash, curl and jq; on Windows set `SCIPUB_BASH` to Git Bash). It never contacts Zenodo (ADR 0004).
- Lint: `pixi run lint` (Lua syntax check only).

## Workflow

1. Read the `SPEC.md` sections your task cites, and your task in `TASKS.md`, before writing anything.
2. Take only a task whose dependencies are `done`. Set its status to `doing (<agent/model>)`.
3. Meet the task's "Done when" condition and run tests and lint. Then:
    - **Ordinary task:** set `done` with a one-line note, and carry on to the next unblocked task.
    - **Checkpoint task** (marked **CHECKPOINT** in `TASKS.md`): set `review`. If the next unblocked task belongs to the **same** checkpoint and depends only on tasks in `done` or in that checkpoint's `review`, continue into it. Otherwise stop. Only Steve sets checkpoint tasks to `done`.
4. Put out-of-scope ideas in the **Proposed** section of `TASKS.md`. Do not implement them.

## Git

1. **One branch per checkpoint:** `cp1-foundation` (T1–T3), `cp2-authoring` (T3b, T3c, T4–T9), `cp3-release` (T10). Create it from the latest `main` when the checkpoint's first task starts.
2. **Commit per task**, message beginning with the task ID: `T4: ce and pu shortcodes`.
3. **Push after every commit** so GitHub Actions runs on Windows and Ubuntu. A task is not done until CI passes on its last commit.
4. **Open a draft pull request** to `main` when the branch is created; mark it ready at the checkpoint. Reason: the pull request is Steve's checkpoint review.
5. **Never push to `main`, merge, rebase shared history or force-push.** Steve merges.

## Mandatory rules

1. **No Python, R or Node in `_extensions/`**, except the Node script and lock files in `_extensions/scipub/node/` for offline HTML maths (ADR 0003), which run only through `filters/htmlmath.lua`. PDF output must need nothing but Quarto and TeX. Python is fine outside `_extensions/` for development and provenance scripts (ADR 0002). Reason: projects install the kit with `quarto add` and nothing else.
2. **pdfLaTeX only** for PDF output. Never switch the engine to XeLaTeX or LuaLaTeX to get past a Unicode error; map the character in the preamble table or route it through a shortcode. Reason: arXiv compatibility (SPEC §2).
3. **Never publish on Zenodo.** Workflows create **drafts** only. Steve moved them from the Sandbox to production zenodo.org on 2026-12-09 (Sandbox sign-in is broken); the publish guard stays. A published DOI cannot be withdrawn.
4. **Never handle credentials.** Zenodo tokens live in GitHub Actions secrets that Steve creates. Do not ask for, print, log or commit a token.
5. **Never invent a source** in the example paper or fixtures. Use real references with DOIs, or mark a value `kind: assumption` (SPEC §6).
6. **Stay inside your task's scope.** Do not edit unrelated files, even to improve them. Reason: each task's diff must be reviewable on its own.
7. **No new dependency or architecture change without an ADR** in `docs/adr/` that Steve has approved.
8. **Cap parallelism.** Any parallel render or test run uses at most `max(1, floor(0.5 × logical CPUs))` workers. Reason: this runs on Steve's working machine.
9. **Deterministic output.** The same input renders byte-identical HTML and LaTeX source (PDF timestamps excepted). Golden files compare the `.tex` and HTML, not the PDF.
10. **Write tests from the done condition, not from your implementation.** Separate test authorship is preferred but not mandatory.

## Conventions

- Canadian English in docs, messages and the example paper; SI units, with Imperial in parentheses only where it helps a reader.
- Warnings and errors name the file, the shortcode or check, and (where Quarto exposes it) the line. Use the `scipub:` prefix so they are easy to grep.
- One Lua file per shortcode or filter; shared helpers in a single `_extensions/scipub/lib/` module.
- Every check in SPEC §8 has a fixture that triggers it.
- Default citation style is numeric; author–date ships as the alternative (SPEC §2).

## Known pitfalls

- **Look up Quarto and Pandoc Lua APIs before using them** (Context7 or the official docs). The shortcode handler signature and `quarto.*` helpers have changed between Quarto versions; pin the version in `pixi.lock` and test against it.
- **pdfLaTeX and Unicode:** any non-ASCII character not in the `newunicodechar` table fails the build. Subscript digits (₂), °, µ, ±, ×, en dash and þ are the usual offenders.
- **siunitx and mhchem together:** load mhchem with `version=4`; check that `\pu` and `\qty` don't clash in the same document.
- **MathJax mhchem:** HTML output must load the mhchem extension explicitly or rely on autoload; test that `\ce{}` actually renders, not just that the page builds.
- **TinyTeX fetches missing packages on first use.** CI must preinstall the package list so a render never depends on a network fetch half-way through, and so golden files don't change when CTAN updates.
- **Windows line endings:** golden files are compared with normalised line endings; set `.gitattributes` accordingly.
- **Hashes:** `pandoc.utils.sha1` hashes bytes. Hash the file as read in binary, or a CRLF checkout on Windows will mark every value stale.

## Related documentation

- `SPEC.md`: scope, design, done conditions
- `TASKS.md`: task board
- `docs/adr/`: architecture decisions
