local add = require("prototypes.recipes.helpers").add_recipe
local function item(name, amount) return {type="item", name=name, amount=amount} end

add{name="ete-cryogenic-heat-exchanger", type="recipe", categories={"cryogenics"}, enabled=false, energy_required=8,
  ingredients={item("lithium-plate",4),item("ice",10),item("plastic-bar",2)}, results={item("ete-cryogenic-heat-exchanger",1)}, allow_productivity=true}
add{name="ete-superconductive-coolant-manifold", type="recipe", categories={"cryogenics"}, enabled=false, energy_required=8,
  ingredients={item("superconductor",2),item("pipe",2),item("steel-plate",1)}, results={item("ete-superconductive-coolant-manifold",1)}, allow_productivity=true}
add{name="ete-cryogenic-expansion-valve", type="recipe", categories={"cryogenics"}, enabled=false, energy_required=10,
  ingredients={item("processing-unit",1),item("lithium-plate",2),item("superconductor",1)}, results={item("ete-cryogenic-expansion-valve",1)}, allow_productivity=true}
add{name="ete-aquilo-cryogenic-regulator", type="recipe", categories={"advanced-crafting"}, enabled=false, energy_required=12,
  ingredients={item("ete-cryogenic-heat-exchanger",1),item("ete-superconductive-coolant-manifold",1),item("ete-cryogenic-expansion-valve",1)}, results={item("ete-aquilo-cryogenic-regulator",1)}, allow_productivity=false, auto_recycle=false}
