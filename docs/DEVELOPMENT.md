# Local development

The mod runtime is in `mod/`; graphics are in `assets/`. The two release ZIPs are generated independently from those directories. The main mod depends on the assets version specified in `mod/info.json`. Tests and original artwork are kept outside the mod, so they never enter the player download.

## Run the regression tests

Install Python 3.9+ and a standalone Lua 5.2+ interpreter (preferably Lua 5.2). From the repository root:

```powershell
python tests/run.py
```

If Lua is not on PATH:

```powershell
python tests/run.py --lua "C:\Lua\lua52.exe"
```

The runner sets the working directory to `mod/` and invokes each suite independently. These tests use mock Factorio objects; they do not launch the game. See [manual test matrix](../tests/IN_GAME.md) for in-game tests. Multiplayer remains unverified.

## Build and install

From the repository root in PowerShell:

```powershell
.\build_factorio.ps1
```

Both ZIPs are generated in `dist/`, with internal directories named from their respective `info.json` files. For a code-only build, use ` .\build_factorio.ps1 -SourceDirectory mod`. For an assets-only build, use ` .\build_factorio.ps1 -SourceDirectory assets`. Alternatively run `python build_packages.py` (or `python build_packages.py --only mod`). To build directly into the Factorio mods folder:

```powershell
.\build_factorio.ps1 -OutputDirectory "$env:APPDATA\Factorio\mods"
```

Remove or move older duplicate installations of the same mod version before testing. Use a disposable save copy.

## Artwork and documentation

`artwork/graphics/` contains the original development resources recovered from 0.7.1 that were omitted from the release. They are not active runtime resources. `docs/screenshots/references/` contains provisional gallery images; add final screenshots to `docs/screenshots/`. Third-party asset notices apply. The root README and license files mirror the copies in `mod/`; keep both copies in sync when editing them.

The full development archive includes the generated assets so the tests and packaging work offline. To regenerate from native Factorio PNGs, see [the renderer documentation](../artwork/visual-complete/README.md). Code-only changes should preserve the assets version and dependency pin. If artwork changes, bump the assets version and update the main mod dependency.
