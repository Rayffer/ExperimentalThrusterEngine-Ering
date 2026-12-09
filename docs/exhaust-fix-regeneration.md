# Regenerating corrected exhaust textures

After regenerating the original ETE graphics, run both commands once in this order from the repository root (requires Python, Pillow, NumPy and SciPy):

```powershell
python artwork/visual-complete/normalize_exhaust.py "C:\path\to\thruster.zip"
python artwork/visual-complete/nozzle_mask.py "C:\path\to\thruster.zip"
```

Use the original Space Age thruster PNG ZIP supplied for the 1.0.3 correction. Do not run these commands repeatedly on already corrected PNGs. The vanilla ZIP is not redistributed in the source update. To reproduce the final pass on the earlier intensity-corrected Assets 1.0.1, execute only nozzle_mask.py once. Disable and remove the temporary ete-nozzle-pilot and ete-exhaust-diagnostics mods before testing the integrated assets.
