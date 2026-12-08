# Changelog

All notable changes to this project are recorded here. Versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added
- Repository scaffold: pixi environment with Quarto from conda-forge, CI on Windows and Ubuntu, licence, ADR template (T1).
- Toolchain (ADR 0001): Quarto 1.11 via pixi, pinned TinyTeX in CI, `tex-packages.txt` preinstall, `latex-auto-install: false` in tests (T2).
- Test harness (ADR 0002): Lua golden-file runner (`pixi run test`, `pixi run test-update`), Lua syntax lint, smoke and self-test fixtures (T2).
