-- JSON migration preserves the renamed item and recipe prototypes.
-- Restore all current Aquilo unlocks, including on direct upgrades from older versions.
local recipes = {
  "ete-cryogenic-heat-exchanger",
  "ete-superconductive-coolant-manifold",
  "ete-cryogenic-expansion-valve",
  "ete-aquilo-cryogenic-regulator",
}
for _, force in pairs(game.forces) do
  local tech = force.technologies["ete-aquilo-cryogenics"]
  if tech and tech.researched then
    for _, name in ipairs(recipes) do
      local recipe = force.recipes[name]
      if recipe then recipe.enabled = true end
    end
  end
end
