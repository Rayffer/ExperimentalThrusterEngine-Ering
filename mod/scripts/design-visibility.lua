-- Synchronize discovered designs with native recipe/item availability.
-- Reference recipes use a private, non-craftable category; no items are issued.
-- Visibility is derived from the existing per-force discovery database, not
-- from placed ghosts, cursor selection, technology alone or a second saved DB.
local discovery = require("shared.discovery")
local research = require("shared.research")
local loadout = require("shared.loadout")
local M = {}

local function canonical_design(name)
  if type(name) ~= "string" or name:sub(1, 13) ~= "ete-thruster-" then return nil end
  local entity = prototypes.entity[name]
  if not entity or entity.type ~= "thruster" then return nil end
  local item = prototypes.item[name]
  if not item or not item.place_result or item.place_result.name ~= name then return nil end
  local design = loadout.get_loadout({name=name})
  if loadout.variant_name(design.modules, design.promethium) ~= name then return nil end
  return design
end

function M.can_select(force, db, name)
  if not force or not discovery.known(db, force.index, name) then return false end
  local design = canonical_design(name)
  return design ~= nil and not research.missing_technology(force, design.modules, design.promethium)
end

function M.sync_design(force, db, name)
  if not canonical_design(name) then return end
  local visible = M.can_select(force, db, name)
  -- The native construction selector may require unlocked recipe results as
  -- well as script visibility. Do not assign this category to any crafter.
  local recipe = force.recipes[name]
  if recipe and recipe.enabled ~= visible then recipe.enabled = visible end
  -- Apply overrides after the recipe change, including explicit false for
  -- unknown designs or designs whose prerequisite research was reversed.
  force.set_script_visible({type="item", name=name}, visible)
  force.set_script_visible({type="entity", name=name}, visible)
  if prototypes.recipe[name] then
    force.set_script_visible({type="recipe", name=name}, visible)
  end
end

-- At most 21 canonical names, not a scan of all prototypes in a modpack.
-- All prototype lookups are done at runtime, after other mods' data stages.
function M.sync_force(force, db)
  M.sync_design(force, db, loadout.variant_name({}, true))
  for i, a in ipairs(loadout.components) do
    M.sync_design(force, db, loadout.variant_name({a}, false))
    M.sync_design(force, db, loadout.variant_name({a}, true))
    for j=i+1,#loadout.components do
      local pair=loadout.sorted_modules(a, loadout.components[j])
      M.sync_design(force, db, loadout.variant_name(pair, false))
      M.sync_design(force, db, loadout.variant_name(pair, true))
    end
  end
end

return M
