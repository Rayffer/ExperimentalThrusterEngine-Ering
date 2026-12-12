local recipes = {"ete-symbiotic-culture", "ete-biofluid-manifold", "ete-biological-containment-frame", "ete-gleba-symbiotic-combustion-chamber"}
local effects = {}
for _, name in ipairs(recipes) do if data.raw.recipe[name] then effects[#effects+1] = {type="unlock-recipe", recipe=name} end end
if #effects == 0 then return end
local prerequisites = {}
if data.raw.technology["planet-discovery-gleba"] then prerequisites[#prerequisites+1] = "planet-discovery-gleba" end
if data.raw.technology["space-platform-thruster"] then prerequisites[#prerequisites+1] = "space-platform-thruster" end
for _, name in ipairs({"agricultural-science-pack", "carbon-fiber"}) do
  if data.raw.technology[name] then prerequisites[#prerequisites+1] = name end
end
data:extend({{type="technology", name="ete-gleba-bioadaptation", icon="__experimental-thruster-engine-ering-assets__/graphics/technology/ete-gleba-bioadaptation.png", icon_size=256, prerequisites=prerequisites, effects=effects, unit={count=3500, ingredients={{"automation-science-pack",1},{"logistic-science-pack",1},{"chemical-science-pack",1},{"space-science-pack",1},{"agricultural-science-pack",1}}, time=30}, order="e[ete]-Gleba"}})
