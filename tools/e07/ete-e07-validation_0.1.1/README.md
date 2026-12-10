# ETE E07 — Experimental validation (development tool)

This companion mod is **not part of the production Core**. It is intended for a disposable single-player save only. It creates and destroys a temporary space platform, fills isolated propellant buffers by script, changes the position/speed of that temporary platform between samples, and directly places experimental prototypes. Never use it in a save you intend to keep playing or in multiplayer. It does not change the acceleration expression, the performance prototypes, or the ETE gameplay code.

## Run (Factorio 2.1.26+)

1. Keep ETE Core 1.1.0 (E06e validated), Assets 1.0.2 and Assets R3 1.0.2 enabled. Install `ete-e07-validation_0.1.0.zip` in the mods directory. For the first experiment prefer only these mods and their dependencies. Use a copy of a single-player save with the Nauvis–Vulcanus route available.
2. In the console (`~`, or the configured console shortcut), enter `/ete-e07 quick`. This is a custom command, not `/c` or a Lua console expression. Do not pause the game while the test runs. No manually built platform is needed.
3. The script prints the result summary. Send `script-output/ete-e07/report.json` even if it reports an error, a mismatch or an inconclusive result. On Windows the default path is `%APPDATA%\Factorio\script-output\ete-e07\report.json`; a portable installation may use a different user-data directory.
4. After the quick report has been reviewed, `/ete-e07 full` tests every ETE design and every standard quality. Copy the quick report elsewhere first; the next run overwrites it.
5. `/ete-e07 stop` cancels a running experiment and writes the partial report. Remove the companion mod and discard the test save when finished.

## What the experiment measures

- Actual fluid loss per tick in each isolated fuel and oxidizer storage; both per-engine and total flow are checked. Fill is derived from the actual buffer amounts and capacities at the beginning of each measured tick, not from requested values alone.
- An indirect thrust estimate from the observed one-tick velocity change and the acceleration expression captured from the game. A no-propellant baseline at the same starting speed and mass removes drag. The expression must be affine in thrust; its zero-thrust prediction is checked against the baseline. If the baseline, mass, units or expression cannot be reconciled, the thrust result is inconclusive, not a pass. Raw speed, weight, baseline delta, impulse and all fluid data are recorded. The conversion assumes the standard 2.1.7+ impulse-to-displayed-thrust units (GN = impulse * 60 / 1e6). The actual runtime contract and test-platform creation still require the first real run.
- Full suite: 22 designs x five quality levels, fixed fill points, the two real prototype thresholds and nearby points, theoretical peak, asymmetric buffers, missing oxidizer, exact-flow and exact-thrust inverse targets. Two- and four-engine physical sets are tested for vanilla and one ETE design. Three measured ticks per case after discarding two settling ticks; refill between ticks to avoid drifting off the operating point.
- Quick suite: vanilla, one standard ETE design and one resonant ETE design, normal and legendary, plus the physical array checks (normally 80 cases). The number of full cases depends on the loaded prototype curves (2,300 in the offline reference harness).

Acceptance tolerances are preliminary: max(1% of expected, 0.12 u/s per engine) for each fluid and max(1%, 0.025 GN per engine) for inferred thrust. Zero-thrust baseline tolerance is max(1e-7, 2% of expected zero acceleration). These are screening tolerances; actual fluid quantization and acceleration-update ordering will be assessed on the real report. An exact-thrust inverse result is inconclusive if force is inconclusive. The model describes uniform steady-state operation, not pipe networks, motion under normal player control, or mixed thruster sets.

## Developer checks

The four production mathematical Lua modules under `shared/` are byte-for-byte copies of E06e, so the diagnostic compares the exact shipped model. `shared/measurement.lua` contains only measurement-specific helpers. The validator uses its own event handler and never requires a production GUI. The deterministic mock harness in the source package exercises all cases, fault injection and cancellation, not the actual Factorio engine.

References: Factorio 2.1 runtime documentation for LuaEntity fluid storage API, LuaSpacePlatform, LuaHelpers::evaluate_expression, ModData; Factorio wiki Thruster (performance and 2.1.7+ thrust display units).

## Differential confirmation (0.1.1)
Run `/ete-e07 confirm` on the same disposable save. This checks 72 cases at three initial speeds, two platform sizes, three designs and two qualities. A blank sample before and after each set of three powered samples must agree at the same mass and speed (absolute delta tolerance 1e-7). The absolute drag-expression check is still recorded, but is not used as the differential acceptance gate in confirm mode. The original quick/full rules remain unchanged. Output is `script-output/ete-e07/confirm-report.json`; the original report is not overwritten. Check that the two measured masses differ before treating the mass test as complete.
