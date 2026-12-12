local add = require("prototypes.recipes.helpers").add_recipe
local function item(name, amount) return {type="item", name=name, amount=amount} end

add{name="ete-symbiotic-culture", type="recipe", categories={"organic"}, enabled=false, energy_required=6,
  ingredients={item("bioflux",2),item("pentapod-egg",1),item("nutrients",5)}, results={item("ete-symbiotic-culture",1)}, allow_productivity=true}
add{name="ete-biofluid-manifold", type="recipe", categories={"organic"}, enabled=false, energy_required=8,
  ingredients={item("carbon-fiber",2),item("jelly",2),item("yumako-mash",2)}, results={item("ete-biofluid-manifold",1)}, allow_productivity=true}
add{name="ete-biological-containment-frame", type="recipe", categories={"organic"}, enabled=false, energy_required=6,
  ingredients={item("carbon-fiber",2),item("plastic-bar",2),item("steel-plate",2)}, results={item("ete-biological-containment-frame",1)}, allow_productivity=true}
add{name="ete-gleba-symbiotic-combustion-chamber", type="recipe", categories={"advanced-crafting"}, enabled=false, energy_required=10,
  ingredients={item("ete-symbiotic-culture",1),item("ete-biofluid-manifold",2),item("ete-biological-containment-frame",1)}, results={item("ete-gleba-symbiotic-combustion-chamber",1)}, allow_productivity=false, auto_recycle=false}
