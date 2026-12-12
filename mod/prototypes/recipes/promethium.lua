local add = require("prototypes.recipes.helpers").add_recipe
local function item(name, amount) return {type="item", name=name, amount=amount} end

-- Promethium dust is consumed throughout the four planetary production branches.
add{name="ete-promethium-crystal-dust", type="recipe", categories={"crushing"}, enabled=false, energy_required=8,
  ingredients={item("promethium-asteroid-chunk",3)}, results={item("ete-promethium-crystal-dust",2)}, allow_productivity=true, auto_recycle=false}

-- Every advanced branch combines its home-planet subsystem with imports from another planet.
add{name="ete-promethium-thermal-null-containment-shell", type="recipe", categories={"metallurgy"}, enabled=false, energy_required=30,
  ingredients={item("ete-vulcanus-combustion-liner",1),item("ete-fulgora-induction-coil",1),item("low-density-structure",2),item("ete-promethium-crystal-dust",4)}, results={item("ete-promethium-thermal-null-containment-shell",1)}, allow_productivity=true}
add{name="ete-promethium-resonance-confinement-coil", type="recipe", categories={"electromagnetics"}, enabled=false, energy_required=30,
  ingredients={item("ete-fulgora-induction-coil",1),item("ete-aquilo-cryogenic-regulator",1),item("processing-unit",2),item("ete-promethium-crystal-dust",4)}, results={item("ete-promethium-resonance-confinement-coil",1)}, allow_productivity=true}
add{name="ete-promethium-bio-damper", type="recipe", categories={"organic"}, enabled=false, energy_required=30,
  ingredients={item("ete-gleba-symbiotic-combustion-chamber",1),item("ete-vulcanus-combustion-liner",1),item("carbon-fiber",2),item("ete-promethium-crystal-dust",4)}, results={item("ete-promethium-bio-damper",1)}, allow_productivity=true}
add{name="ete-promethium-cryo-stabilizer", type="recipe", categories={"cryogenics"}, enabled=false, energy_required=30,
  ingredients={item("ete-aquilo-cryogenic-regulator",1),item("ete-gleba-symbiotic-combustion-chamber",1),item("superconductor",2),item("ete-promethium-crystal-dust",4)}, results={item("ete-promethium-cryo-stabilizer",1)}, allow_productivity=true}

-- Quantum processors are deliberately reserved for this final, non-productive assembly.
add{name="ete-promethium-resonance-core", type="recipe", categories={"advanced-crafting"}, enabled=false, energy_required=60,
  ingredients={item("ete-promethium-thermal-null-containment-shell",1),item("ete-promethium-resonance-confinement-coil",1),item("ete-promethium-bio-damper",1),item("ete-promethium-cryo-stabilizer",1),item("ete-promethium-crystal-dust",8),item("quantum-processor",2),item("processing-unit",10)},
  results={item("ete-promethium-resonance-core",1)}, allow_productivity=false, auto_recycle=false}
