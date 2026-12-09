# Factorio 2.1.26 — manual regression matrix (pending)

Use a disposable copy of a save. Do not use the test scenarios on the main save until verified. Record the version, logs and before/after counts by quality.

| Test | Expected result |
|---|---|
| Fresh game / existing save with research | All seven ETE guide entries visible independently of research, in new and upgraded saves; no duplicate discovery announcements on loading |
| Open each guide in EN and ES | No missing localization or prototype errors; all three simulations render without errors |
| Catalog before first installation | 21 design slots, correct research locks, no undiscovered pair name or numbers in bench; no scroll bars or clipped cards at normal UI scale |
| Choose a pair, insufficient inventory | No discovery until successful paid installation; materials not partially consumed |
| Install a standard pair, then its resonant version | Two distinct discoveries; exact effect and target stats become visible for each |
| Save/reload, dismantle all engines | Discoveries persist independently of installed engines and quality |
| Two players on same force / another force | Same force shares discovery, other force does not; catalog refresh updates unlocked designs |
| Merge forces | Union of libraries; no duplicate discoveries |
| Q/E, force placement and copy/paste | Same native behavior as 0.5.19; configured quality preserved |
| Undo/redo x5, one and several motors, both with and without components | Correct native history, correct ghost and design, exact base and component inventory balance, no duplication |
| Full hub / insufficient components / deferred installation | Transaction rolls back or waits, no loss; save/reload pending designs |
| Clone or destroy platform | No stale active requests, inventory is not duplicated; check logs |
| All unlocked qualities | Base and all components match quality; mining refunds original quality |
| Other mod thrusters | Vanilla and external entities retain behavior; test with Thruster Upgrades and existing mod list |
| 100/500/1000 motors, empty and full pending queue | Measure UPS and script time with show-time-usage before/after; compare with 0.5.19 under same conditions |
| Two-player multiplayer | No desync on install, undo/redo, force change or joining; verify inventories on server |
| Flight balance | Same ship, same quality, same engine count, same route, record speed, fuel use and travel time for all six pairs and core variants |

Automated Lua mocks do not validate native placement, actual fluid flow, GUI rendering, simulation visuals, multiplayer synchronization or UPS. All engine-level tests are pending until executed in Factorio.

## 0.6.1 focused reproduction

- Paste a mixed blueprint containing 11 resonant variants with only a few matching components. Undo all in a single Ctrl+Z, redo all, wait for construction, and repeat five times. Compare both component quantities and base motors by quality.
- When a native configured rebuild cannot be paid, look for `pending configured thruster retained disabled`; verify that the motor supplies **zero thrust** while disabled. Supply parts and look for `pending configured thruster paid in place` with the same unit number. Remove an unpaid motor and confirm that it returns only a base thruster.
- Repeat with two consecutive undo groups and redo them one at a time; ordinary queued base conversions may wait until the redo stack is empty. If the engine does not support script disabling, fallback to base and verify native history separately.
- Open the catalog at 0/21, 1/21 and 21/21 discoveries. Compare panel positions, count, unknown text and quality selection in both languages.

## 0.6.5 — diagnostic overhead and UPS

- In Settings > Mod settings > Map, enable Detailed ETE diagnostics before reproducing construction problems; disable it for normal play. The setting is shared by the map.
- With the same save, mods, blueprint, quality and hub stocks, compare a batch of 100 then 500 then 1000 motors with diagnostics off/on. Use separate reloads for each run.
- Use F4 > show-time-usage and record ETE script time (average/max in ms), UPS and the number of waiting orders. Observe the construction burst and at least 60 seconds of idle time after construction.
- Verify exact component inventory, ghost count, and repeated native undo/redo with both settings. Compare log sizes for the same construction workload.
- A smaller log is not proof of higher UPS: record both. Re-enable diagnostics before sending a reproduction log.

## 0.6.7 — queued installation and chat (historical pacing; use 0.6.8 settings below)

- With all ETE research available, build 80 matching-quality configured motors without their subsystems; pre-discover their designs to isolate installation notifications. Deliver the missing parts to the hub. In 0.6.7, processing completed in eight active ticks after a poll if all parts were available. Current pacing is described in the 0.6.8 section below. Confirm every motor activates, no extra parts are consumed and one grouped message is printed with a sound only if native sound settings allow it.
- Supply parts slowly for at least 10 seconds. Check five-second silent progress summaries and immediate final summary. Repeat with per-user completion-only, individual and disabled settings; test all three sound settings. Discovery announcements remain independent.
- Try two platforms and two players with different preferences. Verify independent summaries and quality-matched costs. Test saving/loading mid-sweep and mid-notification window.
- Undo/redo during a partly paid queue, including tagged vanilla thrusters; check refunds and native history. Cancel pending jobs and check that the final message says no pending installations, not that cancelled motors were installed.
- Profile actual script time using the debug overlay for 80/500 queued motors. Existing paid motors should not be scanned by the scheduler. Current budget is 1–3 transactions per five ticks; retain the conservative default if bursts cause noticeable UPS spikes.

## 0.6.8 — conservative installation pacing

- Use a copy of the affected 0.6.7 save. Keep verbose diagnostics off for performance measurements. The old budget setting is replaced by a new 1–3 attempts per five ticks setting (default 1).
- Profile 500 pending motors without parts for 60 seconds, with hub closed and then open. Record average/max script time and UPS. Deliver all required matching-quality parts. At default speed, up to 12 transactions per second at 60 UPS; 500 successful transactions take about 42 seconds after processing starts, plus any scan/retry delay.
- If a legacy tagged base motor is waiting, check the hub's Redo warning. Finish Redo, or make a normal new construction only if the existing Redo history is no longer needed. Do not clear the pending queue or grant materials. Check that the existing orders resume.
- Recreate a blueprint from installed motors and test that it contains configured ghosts which the hub supplies with vanilla thrusters and matching parts. Verify unpaid motors are disabled immediately and payment enables the same unit number. Compare Q, regular and forced blueprint placement, grouped Undo/Redo, refunds and quality against 0.6.7.
- Repeat saving/loading mid-queue and with a live Redo stack; the upgrade must preserve paid loadouts and pending requests. Measure native placement spikes separately from ETE transaction processing.

## 0.6.12 — native catalog demonstration

- Open Discovery Library in Tips and Tricks in EN and ES, at normal UI scale. Verify native localized captions, horizontal centering, 21 empty slots and both 0/21 counters. Check that the top and bottom of the window are visible; repeat at your usual resolution and UI scale.
- Discover a motor in the real catalog and reopen the tutorial. The demonstration must remain at 0/21 and must not show any model names, costs or statistics.
- Open the actual catalog at 0/21, 1/21 and 21/21: verify positions, quality selection, tooltips, refresh and blueprint placement.
- Verify that opening and closing the tutorial does not affect the save or trigger ETE notifications.

## 0.7.0 — lifecycle

- Upgrade a copy of a 0.6.13 save with paid and unpaid thrusters of mixed quality. Check discoveries, outstanding orders, component quality and inventory before and after the upgrade.
- Destroy or delete a platform with 500 pending thrusters; ensure no false completion message, no components refunded and other platforms keep installing. Repeat with paid thrusters and script destruction without a mining event.
- Mine paid and unpaid thrusters, including full hubs and native undo/redo; check exact component balances. No refunds should arise from the later object-destroyed event.
- Save/reload mid-queue and repeat destruction to verify native registrations persist. Re-profile 500 pending, installed and actively installing engines.
- An incomplete rollback caused by external interference is logged, not automatically compensated. Inspect any such warning before continuing the save.

## 0.7.1 — low-risk refactor smoke test

- Update a copy of the validated 0.7.0 save. Check that designs and queued installations are retained.
- Open the engineering bench, change both component slots and toggle the core; verify that the schematic matches the slots.
- Copy a mixed-quality configured blueprint, place it again, and use the native pipette. Check that design IDs and tags resolve exactly as before.
- Open the live discovery library and its Tips and Tricks demonstration in Spanish.
- Repeat a small queued installation and native Undo/Redo; check the same costs and pacing.

## 1.0.2 — native discovered design selection and compatibility

- Use Factorio 2.1.7 or newer. In a fresh save, research ETE technology without installing any components. Open the remote construction selector (E) on a platform and inspect the Space tab: no undiscovered ETE designs should appear among normally available items. Check any settings that intentionally display locked entries separately.
- Install a first design at the bench with matching-quality components. Check that the corresponding item, entity and reference recipe now have visible force state, that the force recipe is enabled (but cannot be crafted in any machine or by hand), and that the design can be selected as a ghost in the native Space tab. Confirm that undiscovered pairs and R3 variants remain locked, and that no variant reference recipe can be crafted.
- Press Q on a known built engine and on its ghost, including a rare or legendary engine. Check that the selected design and quality match. Also select a discovered configuration from the remote construction menu and, if desired, the quickbar; place it on another platform. Confirm that one base thruster and the exact matching-quality components are consumed, with existing pending-installation behavior if parts are missing.
- Import a blueprint with an undiscovered design. Check that merely importing/placing a ghost or reviving an unpaid engine does not add a discovery or expose it in the selector. Supply the required components and research to complete the installation, then check visibility again.
- Upgrade a 1.0.0 save where some discovered designs have no surviving engines. The selector should restore all discovered designs for which research is still available, without re-announcing discoveries. Save/reload, mine the last instance, and verify that the design remains available.
- In a disposable test, reverse and restore a required research, create another force, and merge forces. Visibility follows the per-force library and research state. Verify that native UI settings for showing locked prototypes and the merged Factoriopedia entries behave as intended.
- Repeat native placement, Undo/Redo and the 500-engine regression. Check both stock counts and the Factorio log. Native selector rendering, Q behavior and construction remain engine-level tests, not validated by Lua mocks.

- Install Thruster Force Control 1.0.0 and set its startup multiplier to 5. Restart/load the save and compare the vanilla and engineered curves at both endpoints. Relative ETE performance must be preserved while all effectiveness values inherit x5. Repeat with x1 and check that the mod also loads without Thruster Force Control.
