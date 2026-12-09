# Internal glow restoration (ETE 1.0.4 / Assets 1.0.2 / Assets R3 1.0.1)

The 21 designs now recover the missing native internal engine light outside the custom hardware masks. The 10% tinted nozzle and exhaust textures remain unchanged. The four approved pilot designs are reproduced exactly.

To regenerate: start from the final tinted, split Assets packages, before glow restoration. Run from the repository root:

```powershell
python artwork/visual-complete/restore_internal_glow.py "C:\path\to\thruster.zip" "C:\path\to\experimental-thruster-engine-ering-assets_1.0.1.zip" "C:\path\to\experimental-thruster-engine-ering-assets-r3_1.0.0.zip" "glow-output\graphics"
Copy-Item glow-output\graphics\*.png assets\graphics\thruster-appearance\complete\ -Force
.\build_factorio.ps1
```

Requires Pillow, NumPy and SciPy. Do not copy the vanilla source archive into a release. The source update contains the corrected PNGs, so this regeneration step is optional. Disable the pilot and diagnostic mods.

Future roadmap item (not implemented): subtle localized crimson reflections near the Promethium Resonance Core; preserve occlusion and existing nozzle and exhaust effects.
