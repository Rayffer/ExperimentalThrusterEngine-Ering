local add = require("prototypes.recipes.helpers").add_recipe
local function item(name, amount) return {type="item", name=name, amount=amount} end

add{name="ete-holmium-winding", type="recipe", categories={"electromagnetics"}, enabled=false, energy_required=6,
  ingredients={item("holmium-plate",2),item("copper-cable",8)}, results={item("ete-holmium-winding",1)}, allow_productivity=true}
add{name="ete-dielectric-capacitor", type="recipe", categories={"electromagnetics"}, enabled=false, energy_required=8,
  ingredients={item("plastic-bar",2),item("supercapacitor",2)}, results={item("ete-dielectric-capacitor",1)}, allow_productivity=true}
add{name="ete-phase-controller", type="recipe", categories={"electromagnetics"}, enabled=false, energy_required=8,
  ingredients={item("processing-unit",2),item("battery",1),item("holmium-plate",1)}, results={item("ete-phase-controller",1)}, allow_productivity=true}
add{name="ete-craft-fulgora-induction-coil", type="recipe", categories={"advanced-crafting"}, enabled=false, energy_required=10,
  ingredients={item("ete-holmium-winding",2),item("ete-dielectric-capacitor",1),item("ete-phase-controller",1)}, results={item("ete-fulgora-induction-coil",1)}, allow_productivity=false, auto_recycle=false}
