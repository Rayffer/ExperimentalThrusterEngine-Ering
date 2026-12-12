-- The JSON migration handles native item/recipe IDs. These are plain strings
-- in ETE-owned bookkeeping; keep all design/loadout/entity IDs unchanged.
local renamed = {
  ["ete-enzyme-culture"] = "ete-symbiotic-culture",
  ["ete-biofiber-mesh"] = "ete-biofluid-manifold",
  ["ete-organic-binder"] = "ete-biological-containment-frame",
  ["ete-gleba-bioadaptive-lattice"] = "ete-gleba-symbiotic-combustion-chamber",
}
for _, entries in pairs(storage.ete_install_notices or {}) do
  for _, entry in pairs(entries) do
    for _, items in pairs(entry.paid or {}) do
      for old, new in pairs(renamed) do
        if items[old] then
          items[new] = (items[new] or 0) + items[old]
          items[old] = nil
        end
      end
    end
  end
end
for _, force in pairs(game.forces) do
  local tech = force.technologies["ete-gleba-bioadaptation"]
  if tech and tech.researched then
    for _, new in pairs(renamed) do
      local recipe = force.recipes[new]
      if recipe then recipe.enabled = true end
    end
  end
end
