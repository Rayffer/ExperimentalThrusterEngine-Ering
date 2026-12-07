-- Restore the new recipe unlocks for already researched ETE technologies.
local unlocks = {
  ["ete-promethium-resonance-engineering"] = {"ete-refine-promethium-chunk", "ete-promethium-thermal-matrix", "ete-promethium-resonance-array", "ete-promethium-bio-damper", "ete-promethium-cryo-stabilizer", "ete-synthesize-promethium-core"},
  ["ete-vulcanus-propulsion"] = {"ete-refractory-ceramic", "ete-tungsten-reinforcement", "ete-thermal-seal", "ete-craft-vulcanus-combustion-liner"},
  ["ete-fulgora-electrodynamics"] = {"ete-holmium-winding", "ete-dielectric-capacitor", "ete-phase-controller", "ete-craft-fulgora-induction-coil"},
  ["ete-aquilo-cryogenics"] = {"ete-cryogenic-insulation", "ete-superconductive-valve", "ete-phase-stabilizer", "ete-craft-aquilo-cryogenic-regulator"},
  ["ete-gleba-bioadaptation"] = {"ete-enzyme-culture", "ete-biofiber-mesh", "ete-organic-binder", "ete-craft-gleba-bioadaptive-lattice"},
}
for _, force in pairs(game.forces) do
  for name, recipes in pairs(unlocks) do
    local tech = force.technologies[name]
    if tech and tech.researched then
      for _, recipe in ipairs(recipes) do
        if force.recipes[recipe] then force.recipes[recipe].enabled = true end
      end
    end
  end
end
