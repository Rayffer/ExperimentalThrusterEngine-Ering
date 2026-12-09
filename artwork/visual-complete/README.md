# Thruster appearance pipeline

All 21 designs reuse the native animated body. The ten standard families share transparent, tracked family overlays with their R3 variants; all eleven R3 models share the same enlarged armoured upper reactor overlay, with a restrained native hull tint (1.00, 0.82, 0.86). Each configuration retains its own synchronized, masked additive light atlases. The six synergy assemblies still occupy the central bay above the nozzle fins. The native inventory icon, original family arrow and R3 badge are used independently of the entity artwork. The 42 schematic cells retain the original sprite names and coordinates.

## Regenerate assets from original Space Age PNGs

From the repository root (PowerShell):

```powershell
python -m pip install pillow numpy opencv-python
python artwork/visual-complete/render.py "C:\Program Files (x86)\Steam\steamapps\common\Factorio\data\space-age\graphics\entity\thruster" --jobs 2
python tests/run.py
.\build_factorio.ps1
```

The full development archive includes the 64 generated PNGs (22 transparent family/core sheets and 42 light sheets) in `assets/graphics/thruster-appearance/complete/`. The command above generates them. To regenerate the engineering bench and reference previews as well, run `python artwork/visual-complete/build_preview.py <native-thruster-sprite-directory>` and copy `ETE-0.9.8-banco-atlas.png` into `assets/graphics/gui/engineering-schematic.png`. The downloadable mod already contains the generated atlases, made from the reduced reference WebPs rather than original PNGs. The generator defaults to validating native source dimensions; use `--reference-webp` only for local experiments with the reference files.

The render includes masked additive illumination, six independent synergy assemblies, authored emissive windows, phased resonant impulses and family-specific nozzle-light modulation. The 0.9.10 exhaust pass strengthens the dedicated R3 flame lookup (28–50% crimson, up to 62% for pure resonance), nozzle-light accent and native plume-glow tint, with all standard textures unchanged. The brighter lookup colours receive more crimson than saturated family colours. Run `python artwork/visual-complete/resonant_exhaust.py` to regenerate the small lookup textures independently. Native exhaust dimensions, timing, and dark smoke are retained. The light offset remains an approximation from the previous pilot. The 0.9.10 appearance was validated in-game by the author; quantitative VRAM measurements and native-PNG regeneration remain separate checks. The 0.9.3 art is retained. Non-native layouts use a tint-only fallback, avoiding obsolete overlays without paired light masks. The source and derived graphics retain the third-party rights notices.

The original manufactured Promethium Resonance Core inventory icon is intentionally retained. The reactor art represents processed powder and engineered matrices in a sealed containment module, not a raw crystal. Legacy crystal art is not used by the renderer.

`python tests/synergy-emission.py` validates the masks and the shared R3 reactor. The full preview builder also checks module occlusion across the 64 frames.

The 0.9.11 release softens the crimson exhaust for Chimera, Janus and Aquilo R3; the 1.0.0 release preserves those settings. Generated preview images are intentionally excluded from the repository.
