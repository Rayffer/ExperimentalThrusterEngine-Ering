-- Preserve unlocks after native prototype renames.
local recipes = {
  "ete-promethium-crystal-dust",
  "ete-promethium-thermal-null-containment-shell",
  "ete-promethium-resonance-confinement-coil",
  "ete-promethium-bio-damper",
  "ete-promethium-cryo-stabilizer",
  "ete-promethium-resonance-core",
}
for _, force in pairs(game.forces) do
  local tech = force.technologies["ete-promethium-resonance-engineering"]
  if tech and tech.researched then
    for _, name in ipairs(recipes) do
      local recipe = force.recipes[name]
      if recipe then recipe.enabled = true end
    end
  end
end
