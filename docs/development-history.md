> Historical development notes through 0.6.9. Not a current usage guide. See ../README.md and ../changelog.txt.

# Experimental Thruster Engine-ering 0.6.9

Current release: exact 0.5.19 balance restored except for targeted Chimera and Aurora improvements. The 0.6.8 bounded construction queue, Tips and Tricks and discovery library are preserved. The following sections from older releases are historical and may not describe current behavior.

- Seven native guide entries (English/Spanish) cover installation, components, performance, synergies, resonance, blueprints and catalog. Two isolated scenes illustrate flow and ghost reconstruction.
- 21 configurations: 4 single components, 6 pairs, 10 resonant versions and the standalone core. Unknown paired target effects are hidden in the bench until paid installation. Factoriopedia remains public technical reference.
- Discoveries are persistent per force, quality-independent, and preserved across force merges. Existing discoveries and installed engines are imported. Standard and resonant designs are separate.
- Chimera: low-flow thrust via +50% flow (+150% R3); Aurora: earlier full-flow response via −22% fill thresholds (−66% R3), with +8% upper flow (+24% R3). All other 17 designs exactly match 0.5.19.
- Performance balance applies to all installed engines on update; internal prototype names, recipes, technology IDs and save data are retained.
- Run `lua tests/regression.lua` from the mod root for pure Lua and mocked API checks. See `tests/IN_GAME.md` for engine-level checks.

---

# Experimental Thruster Engine-ering 0.5.0

Factorio 2.1 + Space Age. This is an experimental prototype; the changes in this release have not yet been validated in-game.

## In-game use

1. Research the planetary engineering technology for any planet you have reached. The four branches are independent; no combination of planets is required.
2. Craft the component unlocked by that branch.
3. Select a placed space thruster with the mouse and press **Ctrl + E** to open its engineering interface.
4. Install up to two different planetary components and optionally a Promethean resonance core. Apply the configuration. Components are taken from and returned to the space platform hub inventory.
5. Mining returns the base thruster at its original quality and its installed components. Use the discovered designs shortcut to place a previously installed design as a reusable blueprint. Missing components are fitted automatically once available in the hub.

Factorio does not expose a general left-click selection event for arbitrary entities to mods. Therefore the interface is opened with a custom key binding after selecting the thruster, rather than automatically on the initial click.

## Planetary branches

- **Vulcanus – Carbide combustion liner:** tungsten carbide, calcite and steel. High thrust, higher consumption.
- **Fulgora – Holmium induction coil:** holmium, superconductors and copper. Flow stabilization and improved efficiency.
- **Gleba – Bioadaptive catalytic lattice:** bioflux, carbon fiber and a pentapod egg. Lower propellant consumption.
- **Aquilo – Cryogenic thermal regulator:** lithium, ice and a superconductor. Strong efficiency bonus with a small thrust trade-off.

Each branch is independently gated by its planet discovery (when that technology exists) and the Space Age thruster technology. The player can benefit from the first planet visited without visiting another.

## Promethean path

Promethium chunks are refined in a crusher into Promethean crystal dust; the dust is combined with a quantum processor and processing units to create a resonance core. The core is installed in the motor interface and amplifies the other installed subsystems. Chunks are the vanilla Promethium asteroid resource gathered by asteroid collectors near the Shattered Planet; the mod does not add an artificial chunk-generation recipe.

## Technical implementation

Thruster performance fields are prototype-stage values, not writable runtime entity properties. The interface therefore swaps the selected entity for a pre-generated prototype variant representing its selected loadout. Variants are generated for every available one- and two-component combination, with and without the Promethean core. The script attempts to preserve position, direction, force, health, colour and both fluidbox contents during the swap.

The first iteration supports two planetary sockets plus one Promethean core. Component effects are deliberately hidden from the in-game GUI to encourage experimentation. Values are balance placeholders and should be tuned after in-game testing.


## Factoriopedia
Planetary subsystem items and their crafting recipes, plus the Promethean resonance core and its synthesis recipe, are visible as combined Recipe/Item entries. Internal Promethean dust and configured thruster variants remain hidden to avoid clutter.


## Version 0.2.6

- Replaces dropdowns and checkbox with an engineering schematic: two planetary component sockets, a central thruster preview, and a dedicated Promethean resonator socket.
- Component sockets use filtered item selectors and prevent duplicate planetary components.
- Installation and removal now use the current space platform hub inventory (`hub_main`), including its connected cargo-bay capacity; the player inventory is not used. If no platform hub inventory is available, the operation is refused without consuming anything.
- Promethean crystal dust and its refining recipe are now visible in Factoriopedia as a Recipe/Item entry.


## Version 0.2.8

- Fixes a GUI lookup bug: the component sockets are nested inside frames, but earlier versions searched only the top-level frame. As a result, Apply read the sockets as empty and ignored the selected components.
- The duplicate-component check now uses the same recursive lookup.
- Component inventory handling remains hub-only by design; items in the personal inventory are not used.

## 0.2.9 – Expanded manufacturing chains

- Planetary thruster components now require three dedicated intermediate products each.
- Intermediate recipes allow productivity; final planetary components do not.
- Promethium dust is consumed in all four advanced planetary branches.
- Promethium production imports components from other planets and uses exactly two Quantum Processors in the final Resonance Core recipe.
- The final Resonance Core recipe does not allow productivity.
- Promethium thruster modifiers are now 0.92 fluid volume, 0.90 fluid usage and 1.20 effectivity.

## 0.2.10 – Inventory and crafting layout

- Dedicated rows after the vanilla planetary products; Promethean dust and advanced intermediates before science packs.
- Final components appear in a dedicated Space row after space-platform equipment.
- Recipes use the same subgroup and order as their output items.
- The five final items use the existing PNGs under `graphics/icons/` (64-pixel icon size assumed). The full 0.2.11 package includes a reconstructed graphics directory.

## 0.2.11 – Complete package

- Includes all Lua, locale, metadata, migration, five final item icons, five technology images and the GUI thruster sprite.
- Icons and technology images were reconstructed from previously generated artwork; the exact local graphics directory was not available.
- Recipes and items explicitly retain their visibility and use the same subgroup, order and icon. Missing required vanilla ingredients/categories are reported rather than silently omitting recipes.
- Existing researched ETE technologies unlock the added recipes during migration.
- No balance, recipe costs or runtime thruster-control changes.
- Extract or install the ZIP as a normal mod; remove any duplicate loose folder of the same mod.
- Validated with a mock Lua data stage, not the actual Factorio executable.

## 0.2.12 – Intermediate item artwork

- Includes 17 new custom RGBA item icons (64 × 64 px). Recipes inherit their output item icon.
- Existing final component icons and other graphics, balance, recipes and runtime logic are unchanged.


## 0.2.13 - Localization fix

- Added missing copy/paste, blueprint installation and schematic connector locale keys in English and Spanish.
- No gameplay, recipe, graphics or runtime code changes.


## 0.2.14 – Research costs and descriptions

- English and Spanish descriptions for all 22 component/intermediate items, their recipes, the 21 configured thrusters, and the five technologies.
- Vulcanus, Fulgora and Gleba: 3,500 research units, 30 seconds per unit; automation, logistic, chemical, space and the respective planetary science pack.
- Aquilo: 5,000 units, 30 seconds per unit; the same four common packs plus cryogenic science.
- Promethean engineering: 10,000 units, 60 seconds per unit; all vanilla Space Age science packs except military and production.
- Existing prerequisites, recipes, graphics and thruster performance are unchanged. Existing researched technologies remain researched.

## 0.2.15 — Final component recycling

The five final component manufacturing recipes now use `auto_recycle = false`, so vanilla recycling returns the component itself instead of its ingredients. All 17 intermediate recipes retain their previous recycling behavior. Quality modules are unchanged.

## 0.2.16 — Promethean crystal dust recycling

Promethean crystal dust now also uses self-recycling (`auto_recycle = false` on `ete-refine-promethium-chunk`). Refining retains productivity. The remaining 16 intermediate products and all five final components retain their existing recycling behavior.

## 0.2.17 - Restore installed components in the engineering GUI

- Ctrl+E preselects the installed planetary components and Promethean core using the choose-elem-button item initialization parameter.
- Read the actual thruster prototype name instead of trusting a cached loadout.
- No changes to recipes, graphics, research, recycling or thruster statistics.

## 0.2.18 – Engineering GUI labels

- Renamed planetary sockets to Planetary Component Alpha/Beta and the core socket to Promethean Resonance Core (English and Spanish).
- Fixed socket card width at 130 GUI pixels and enabled label wrapping at 118 pixels.
- Corrected the description to match the schematic and wrapped status messages.
- No changes to installation, loadouts, recipes, technologies, graphics or performance.

## 0.2.19 - Engineering bench redesign

- Enlarged technical schematic with planet-colored connection lines.
- Live installed/pending/missing state, hub stock, current versus proposed performance multipliers, and readiness indicator.
- Shared performance definitions for data and runtime; original multipliers unchanged.
- No changes to recipes, technologies, recycling, installation transaction or existing item graphics.

## 0.2.20 - GUI frame style compatibility

- Move bench content into a vertical flow and apply spacing to that flow instead of the frame.
- All previous schematic, diagnostics and inventory functionality retained.

## 0.2.21 - Full-flow fill threshold diagnostics

- Show the actual upper performance-curve fill threshold as a percentage; compare it in percentage points. The runtime prototype is authoritative, with vanilla/shared-factor fallback.
- Green indicates earlier full-flow response, red indicates later response; this is not a universal efficiency ranking. Bars remain relative to vanilla.
- Thresholds above 100% are displayed without clamping; tank capacities and all existing performance multipliers are unchanged.


## 0.2.22 - Technical engineering terminology

- Refine English and Spanish engineering bench labels, diagnostic tooltips, reference normalization and subsystem inventory status.
- Retain the absolute full-flow fill threshold, normalized bars and installed-versus-target comparison introduced in 0.2.21.
- No gameplay, graphical or runtime code changes.

## 0.2.23 - Crimson Promethean art, source graphics and rated thrust

- Six Promethean item icons updated to crimson, with finely crushed dust and no container; research icon updated to match.
- Original-resolution individual source PNGs are kept directly in `graphics/` (not loaded as item icons). Planetary intermediates and final icons were recovered from original generated sheets and cropped without resizing. Research images reuse the corresponding component source. `graphics/icons/` holds 64x64 item icons, `graphics/technology/` holds 256x256 research icons; the schematic is native size.
- Symmetric fixed-width side columns and zero outer margins. Crimson Promethean GUI connection.
- Rated thrust row (GN, upper curve endpoint, current entity quality); comparison bars normalized to an unmodified thruster of identical quality. Existing open benches without the new row are closed safely.
- No changes to recipes, technologies, recycling, installation transaction or performance factors.

## 0.2.24 - Refined Promethean subsystem artwork

- Four Promethean subsystems, the integrated resonance core and its research icon now use processed crimson material rather than intact asteroid fragments. The core incorporates thermal fins, electromagnetic windings, biological damping and cryogenic cooling.
- Retain the loose crystal-dust icon and all original-resolution graphics directly in graphics/. Updated assets are cropped at their native source resolution; game icons remain 64x64 and the technology icon 256x256.
- Graphics only; no gameplay or Lua changes.

## 0.2.28 - Regime-specific subsystem synergies

- Planetary factors (fill / flow / effectivity): Vulcanus 0.90 / 1.40 / 0.95; Fulgora 1.02 / 1.05 / 1.25; Gleba 1.12 / 0.75 / 1.40; Aquilo 0.85 / 0.90 / 1.40.
- Core direct factors: 0.96 / 0.95 / 1.10. The core triples the signed fractional bonuses of the active two-component synergy, not the entire multiplier.
- Synergies: VF upper flow +25%; VG lower flow +35%; VA upper effectivity +18%; FG lower effectivity +35%; FA both fill thresholds -15%; GA upper flow -10%, upper effectivity +15%. With the core, each of these bonuses is multiplied by three.
- Separate min/max prototype endpoints; bench shows both operating regimes and installed/target synergy. Bars use a 0–4x reference scale. Rated thrust remains the upper endpoint, not necessarily peak thrust.
- Existing prototype names and installed loadouts retained. No changes to recipes, research costs, graphics, recycling or installation logic.

## 0.2.29 - Native Factoriopedia association (experimental)

- Every configured thruster has a same-name disabled reference recipe documenting the component costs; no technology unlocks it. Native graph availability requires in-game verification.
- Variant-specific simulations replace the single-variant diagnostic scene.
- Six synergy designations: Helios, Chimera, Janus, Zephyr, Aurora, Endurance; R³ denotes a Promethean-resonant configuration. Internal entity/item IDs and balance remain unchanged.

## 0.2.30 - Engineering discovery

- The engineering bench becomes available once the player's force has researched any of the five ETE technologies. Opening it before then displays a localized explanation.
- Native Tips and Tricks entry with a research OR trigger, localized instructions and the configured key binding. No additional research or fixed planet order is required.
- Existing research, thruster prototypes, manufacturing, graphics, and copy/paste and blueprint mechanics are unchanged.


## Precision Engineering (0.4.0)

All newly installed subsystems, including the Promethean Resonance Core, must have exactly the base thruster's quality. Blueprint builds wait for the required quality; settings paste uses the destination thruster quality. Disassembly returns the paid component quality. Existing pre-0.4.0 parts are treated as normal quality and can be refitted or removed without promoting them. Ctrl+Shift+E opens the discovered designs catalog.

## 0.5.0 – Propulsion Identity

Use Ctrl+E and click a component slot to open its fixed-quality palette; right-click clears the slot. Ctrl+Shift+E opens the discovered designs catalog, where quality buttons select the base thruster quality and standard/R³ variants are paired. Engine animation and item icons use model tints; R³ engines use crimson body tinting and retain the family exhaust palette. Exhaust lookup textures are generated for ETE, not copied from another mod.

## 0.5.9 – Construction and research integration

- Planetary components are selectable only after their individual engineering technologies are researched. The core slot remains locked until Promethean engineering is researched. Tagged blueprints wait for both research and matching-quality materials.
- ETE variants use the vanilla thruster as their native placement item. Q retains the game's native behavior and picks the base thruster, not a configured ETE blueprint. Use Ctrl+Shift+E or native blueprint copy/paste to reproduce a discovered configuration.
- ETE variants have separate fast-replacement groups. Super-force construction may use native deconstruction and rebuilding when replacing a different prototype; normal non-ETE entities are untouched.
- Reviving an ETE ghost with a base thruster still requires paid components. A queued reconfiguration of an existing motor consumes only newly required parts.
- The catalog uses its spare cell for a discovered-design count.

## 0.5.11 – Platform construction dashboard

Open the space platform hub to view its read-only ETE construction queue. The dashboard groups pending configurations by design and exact quality, separates existing motors from ETE-tagged ghosts, and estimates outstanding demand against available hub stock. Components already installed at the correct quality are excluded from demand; potential returns and deconstruction-marked motors are excluded. Stock is not reserved and logistics requests are not changed. The amber clock above a built motor means its ETE configuration is still queued; it disappears on completion or cancellation. Native construction ghosts remain visible as usual.


## 0.5.14 — Native construction history

ETE attempts to associate configured thruster placements with the existing native construction undo item. It does not bind or intercept the undo/redo keys, create a separate entry for component deliveries, or rewrite ambiguous or paired native replacement actions. Native undo/redo events restore ETE design metadata on matching ghosts. Construction still uses the normal paid installation and deferred queue path. Placement history association is best-effort; legacy actions without metadata are not migrated. See `[ETE history]` entries in `factorio-current.log` for in-game diagnostics. Actual Factorio undo/redo behavior requires in-game verification; the release has been checked using Lua syntax validation and a mocked native history API.


## 0.5.15 — Construction history regression rollback

The 0.5.14 native undo-action mutation experiment was reverted following an in-game regression. The 0.5.13 build path is restored. The `[ETE history]` log now observes relevant placements, replacements, native undo and redo notifications, and the next tick without modifying either stack. Existing native entries created by 0.5.14 are not rewritten. Test with freshly placed designs (ideally a copy of a save from before 0.5.14) and provide the history lines from `factorio-current.log` if redo fails. No performance diagnostic changes are included.

## 0.5.16 — Experimental native fast replacement

Paid installations use `can_fast_replace` and `create_entity{fast_replace=true,spill=false}` with the existing engine still in place. ETE variants share the base thruster replacement group; native controls and third-party prototypes are not changed. No separate history actions are created. If native replacement is rejected, the component transaction is rolled back, and the original remains in place where the native call fails safely. Existing exact construction actions receive only a namespaced design tag; redo restores this metadata on matching base ghosts or queues a matching built base motor. No older history entries are repaired. Native fluid transfer is left to Factorio. Test this experimental release on a copy of a save; especially recheck forced replacement, refunds, fluid retention and Undo/Redo. See `[ETE history]` in the game log.


## 0.5.17 — Experimental native construction history binding

Paid fast replacements may pass player and undo_index for an unambiguous construction action when redo is empty. The history module verifies the resulting action and all unrelated actions before pruning redundant old actions. If verification fails it leaves the resulting native history untouched and logs the reason. Configured motors restored with sufficient matching parts pay directly without two replacements. If parts are missing, the previous normalization and queue path remains. Test on a copy of the save: native fast replacement with a player may have engine-specific inventory or history effects that cannot be validated outside Factorio. Existing invalid history is not repaired.

### 0.6.1 grouped history and catalog

Configured rebuilds without materials retain their native entity and are disabled until full payment where the engine supports script disabling. Mining an unpaid motor returns only the base motor. Automatic swaps of pending base motors wait while the owner has redo entries, to avoid discarding unrelated native history. The compatibility fallback uses the actual vanilla prototype. Native grouped history and disable behavior require in-game verification. The catalog keeps fixed positions. Only Chimera and Aurora pair bonuses change: low-flow usage +12% (+36% R³) and full-flow usage +8% (+24% R³), respectively.


## 0.6.2 – Guide and catalog polish
- Seven native guide entries are visible without research, with dedicated diagrams. The new guide IDs may reset the read state once. Gameplay unlocks remain unchanged.
- The discovery catalog uses a natural-size 3-column grid, with 21 fixed design slots and no scroll pane.
- No changes to construction, history, balance or performance.
