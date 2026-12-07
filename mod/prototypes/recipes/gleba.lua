local add = require("prototypes.recipes.helpers").add_recipe
local function item(name, amount) return {type="item", name=name, amount=amount} end

add{name="ete-enzyme-culture", type="recipe", categories={"organic"}, enabled=false, energy_required=6,
  ingredients={item("bioflux",2),item("pentapod-egg",1),item("nutrients",5)}, results={item("ete-enzyme-culture",1)}, allow_productivity=true}
add{name="ete-biofiber-mesh", type="recipe", categories={"organic"}, enabled=false, energy_required=8,
  ingredients={item("carbon-fiber",2),item("yumako-mash",2),item("nutrients",5)}, results={item("ete-biofiber-mesh",1)}, allow_productivity=true}
add{name="ete-organic-binder", type="recipe", categories={"organic"}, enabled=false, energy_required=6,
  ingredients={item("bioflux",2),item("jelly",2),item("spoilage",1)}, results={item("ete-organic-binder",1)}, allow_productivity=true}
add{name="ete-craft-gleba-bioadaptive-lattice", type="recipe", categories={"advanced-crafting"}, enabled=false, energy_required=10,
  ingredients={item("ete-enzyme-culture",1),item("ete-biofiber-mesh",2),item("ete-organic-binder",1)}, results={item("ete-gleba-bioadaptive-lattice",1)}, allow_productivity=false, auto_recycle=false}
