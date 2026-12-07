local add = require("prototypes.recipes.helpers").add_recipe
local function item(name, amount) return {type="item", name=name, amount=amount} end
local function fluid(name, amount) return {type="fluid", name=name, amount=amount} end

add{name="ete-refractory-ceramic", type="recipe", categories={"metallurgy"}, enabled=false, energy_required=6,
  ingredients={item("calcite",4),item("stone-brick",2),item("sulfur",2)}, results={item("ete-refractory-ceramic",1)}, allow_productivity=true}
add{name="ete-tungsten-reinforcement", type="recipe", categories={"metallurgy"}, enabled=false, energy_required=8,
  ingredients={item("tungsten-carbide",3),item("steel-plate",2)}, results={item("ete-tungsten-reinforcement",1)}, allow_productivity=true}
add{name="ete-thermal-seal", type="recipe", categories={"crafting-with-fluid"}, enabled=false, energy_required=6,
  ingredients={item("plastic-bar",2),item("copper-cable",2),fluid("lubricant",10)}, results={item("ete-thermal-seal",2)}, allow_productivity=true}
add{name="ete-craft-vulcanus-combustion-liner", type="recipe", categories={"advanced-crafting"}, enabled=false, energy_required=10,
  ingredients={item("ete-refractory-ceramic",2),item("ete-tungsten-reinforcement",1),item("ete-thermal-seal",2)}, results={item("ete-vulcanus-combustion-liner",1)}, allow_productivity=false, auto_recycle=false}
