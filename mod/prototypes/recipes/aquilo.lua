local add = require("prototypes.recipes.helpers").add_recipe
local function item(name, amount) return {type="item", name=name, amount=amount} end

add{name="ete-cryogenic-insulation", type="recipe", categories={"cryogenics"}, enabled=false, energy_required=8,
  ingredients={item("lithium-plate",4),item("ice",10),item("plastic-bar",2)}, results={item("ete-cryogenic-insulation",1)}, allow_productivity=true}
add{name="ete-superconductive-valve", type="recipe", categories={"cryogenics"}, enabled=false, energy_required=8,
  ingredients={item("superconductor",2),item("pipe",2),item("steel-plate",1)}, results={item("ete-superconductive-valve",1)}, allow_productivity=true}
add{name="ete-phase-stabilizer", type="recipe", categories={"cryogenics"}, enabled=false, energy_required=10,
  ingredients={item("processing-unit",2),item("lithium-plate",2),item("battery",1)}, results={item("ete-phase-stabilizer",1)}, allow_productivity=true}
add{name="ete-craft-aquilo-cryogenic-regulator", type="recipe", categories={"advanced-crafting"}, enabled=false, energy_required=12,
  ingredients={item("ete-cryogenic-insulation",1),item("ete-superconductive-valve",1),item("ete-phase-stabilizer",1)}, results={item("ete-aquilo-cryogenic-regulator",1)}, allow_productivity=false, auto_recycle=false}
