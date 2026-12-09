-- Rebase ETE's relative multipliers on the latest vanilla performance curve.
-- The optional Thruster Force Control dependency orders its final-fixes first.
-- Other mods executing their final-fixes after ETE may still require ordering.
local performance=require("shared.performance")
local loadout=require("shared.loadout")
local thrusters=data.raw.thruster or {}
local base=thrusters.thruster
if base then
  local group=base.fast_replaceable_group
  if not group or group=="" then group="ete-thruster-native-replacement" end
  base.fast_replaceable_group=group
  for name,entity in pairs(thrusters) do
    if name:find("ete-thruster-",1,true)==1 then
      local design=loadout.get_loadout(entity)
      if loadout.variant_name(design.modules,design.promethium)==name then
        entity.min_performance=performance.scaled_point(base.min_performance,design.modules,design.promethium,"min")
        entity.max_performance=performance.scaled_point(base.max_performance,design.modules,design.promethium,"max")
        -- Capacity and fuel conditions can be changed alongside the curve.
        for _,field in ipairs({"fuel_fluid_box","oxidizer_fluid_box","minimum_fuel_temperature","maximum_fuel_temperature","minimum_oxidizer_temperature","maximum_oxidizer_temperature"}) do
          entity[field]=table.deepcopy(base[field])
        end
      end
      entity.fast_replaceable_group=group
      entity.next_upgrade=nil
    end
  end
end

-- A reference recipe is a selector entry, never a production route. Remove
-- our private category if a mod added every recipe category to its machines.
for _, prototypes_of_type in pairs(data.raw) do
  for _, prototype in pairs(prototypes_of_type) do
    local categories = prototype.crafting_categories
    if categories then
      for i = #categories, 1, -1 do
        if categories[i] == "ete-design-reference" then table.remove(categories, i) end
      end
    end
  end
end
