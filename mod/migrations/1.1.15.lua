-- The JSON migration renames the items and recipes. Restore research unlocks.
-- No ETE runtime storage uses these intermediate IDs.
local recipes = {
  "ete-cryogenic-heat-exchanger",
  "ete-superconductive-coolant-manifold",
  "ete-phase-stabilizer",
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
