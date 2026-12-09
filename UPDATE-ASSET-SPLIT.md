# ETE — Mod Portal asset split

Apply this small source patch to the repository **after** the final tinted 1.0.3 / Assets 1.0.1 source update. It contains no animation PNGs. If you have not applied that update yet, do so first; otherwise your local build will use the older graphics.

The repository continues to store all graphics under `assets/graphics/`. Do not move or duplicate any PNGs. `assets-resonance/` contains metadata, the thumbnail, and license notices only. `build_factorio.ps1` routes the 22 `*-r3-light-[12].png` atlases into the resonance package at build time. All other graphics stay in the original assets package. The existing artwork generation layout is unchanged. Review `mod/README.md` against your local edits, and update any root README or release instructions that still refer to two packages. If you use `build_packages.ps1` as your packager instead, replace it with this script (either filename works).

## Build

```powershell
.\build_factorio.ps1                         # All three ZIPs
.\build_factorio.ps1 -Only mod               # Code only
.\build_factorio.ps1 -Only assets            # Both graphics packages
.\build_factorio.ps1 -Only core-assets       # Original graphics package only
.\build_factorio.ps1 -Only resonance         # R3 light package only
```

The script validates 64 animation atlases, both dependency version pins, LFS pointers, the 50-character name/title limit, ZIP entry hashes, and a conservative maximum of 262,100,000 bytes per archive. It does not publish automatically. PowerShell was not available in the preparation environment; test the script on Windows.

## Publication order

1. `experimental-thruster-engine-ering-assets_1.0.1.zip` (existing Assets mod).
2. `experimental-thruster-engine-ering-assets-r3_1.0.0.zip` (new Internal mod, title Experimental Thruster Engine-ering - Assets R3).
3. `experimental-thruster-engine-ering_1.0.3.zip` (main mod).

Versions retained on the assumption that the rejected builds were not published. If any of these versions is already published, increment its version and update the main mod dependency pin before publishing a changed archive. Install all three ZIPs for manual testing. Disable diagnostic and pilot mods. Existing engine prototype names and runtime storage are unchanged; no migration is introduced.

## Validation performed

All original graphics files are present exactly once across the two packages, with identical PNG bytes. The common thumbnail and legal notices are intentionally included in both. All three archives passed ZIP CRC and SHA-256 entry verification and are below 262.1 MB. An offline Lua test applied the actual appearance module to all 21 variants and resolved all ETE texture references to real files in the packages. Factorio and PowerShell were not executed; verify the actual game load, existing save and Windows packager before publication. The full development test suite was not available in this session.
