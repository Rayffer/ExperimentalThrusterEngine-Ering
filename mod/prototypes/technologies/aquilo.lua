local recipes = {"ete-cryogenic-heat-exchanger", "ete-superconductive-coolant-manifold", "ete-cryogenic-expansion-valve", "ete-aquilo-cryogenic-regulator"}
local effects = {}
for _, name in ipairs(recipes) do if data.raw.recipe[name] then effects[#effects+1] = {type="unlock-recipe", recipe=name} end end
if #effects == 0 then return end
local prerequisites = {}
if data.raw.technology["planet-discovery-aquilo"] then prerequisites[#prerequisites+1] = "planet-discovery-aquilo" end
if data.raw.technology["space-platform-thruster"] then prerequisites[#prerequisites+1] = "space-platform-thruster" end
for _, name in ipairs({"cryogenic-science-pack", "cryogenic-plant", "quantum-processor"}) do
  if data.raw.technology[name] then prerequisites[#prerequisites+1] = name end
end
data:extend({{type="technology", name="ete-aquilo-cryogenics", icon="__experimental-thruster-engine-ering-assets__/graphics/technology/ete-aquilo-cryogenics.png", icon_size=256, prerequisites=prerequisites, effects=effects, unit={count=5000, ingredients={{"automation-science-pack",1},{"logistic-science-pack",1},{"chemical-science-pack",1},{"space-science-pack",1},{"cryogenic-science-pack",1}}, time=30}, order="e[ete]-Aquilo"}})
