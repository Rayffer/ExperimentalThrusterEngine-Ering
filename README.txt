ETE 1.1.0 development - E04 overlay curves - directional flow style hotfix

Cumulative source update from Core 1.0.5 (also applies over E03 Catalog Tabs). Merge mod/ into your Core source. Assets and Assets R3 remain exactly 1.0.2; no PNGs, build script changes, or extra dependencies required. Replace earlier development Core ZIP; do not install this source archive.

Ctrl+Shift+E > Propulsion Analysis. Select up to four discovered designs and a shared unlocked quality. Switch Thrust/Flow/Effectivity, move the fill slider. The 101-column plot samples the real prototype curve, including breakpoints and attained peak; coincident curves alternate colours. At zero fill the engine is off and efficiency undefined. The table retains exact calculated values, not raster approximations.

Tests: run each tests/*test.lua and tests/legacy-regression.lua from the Core root using Lua or tests/run_lua.py (liblua5.4). Tested outside Factorio; GUI raster appearance and performance require in-game validation. No new periodic work or hidden surfaces.

Hotfix: set only the spacing property supported by each directional flow. The catalog GUI mock now rejects invalid directional spacing assignments.
