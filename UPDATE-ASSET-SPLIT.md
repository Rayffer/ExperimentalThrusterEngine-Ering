# ETE — Mod Portal asset split

Apply this cumulative source update over the 1.0.2 repository (or any of the subsequent 1.0.3 builds). It includes the corrected nozzle and flame textures, restored internal lighting atlases, and the final R3 asset split. See docs/internal-glow-release.md.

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

1. `experimental-thruster-engine-ering-assets_1.0.2.zip` (existing Assets mod).
2. `experimental-thruster-engine-ering-assets-r3_1.0.1.zip` (existing Internal mod, title Experimental Thruster Engine-ering - Assets R3).
3. `experimental-thruster-engine-ering_1.0.4.zip` (main mod).

Versions incremented because the preceding versions have already been published. The 1.0.4 main mod pins Assets 1.0.2 and Assets R3 1.0.1. No graphical or Lua changes were made relative to the final prepared glow-restoration build. The prior version changelogs are retained from the preceding split release; the new entries describe the internal glow restoration. Install all three ZIPs for manual testing. Disable diagnostic and pilot mods. Existing engine prototype names and runtime storage are unchanged; no migration is introduced.

## Validation performed

All graphics files are present exactly once across the two packages. Only the 42 lighting atlases have changed relative to the preceding split release; all other graphical bytes are preserved. The common thumbnail and legal notices are intentionally included in both. All three archives passed ZIP CRC and SHA-256 entry verification and are below 262.1 MB. An offline Lua test applied the actual appearance module to all 21 variants and resolved all ETE texture references to real files in the packages. Factorio and PowerShell were not executed; verify the actual game load, existing save and Windows packager before publication. The full development test suite was not available in this session.
