local recipes = {"ete-refractory-ceramic", "ete-tungsten-reinforcement", "ete-thermal-seal", "ete-vulcanus-combustion-liner"}
local effects = {}
for _, name in ipairs(recipes) do if data.raw.recipe[name] then effects[#effects+1] = {type="unlock-recipe", recipe=name} end end
if #effects == 0 then return end
local prerequisites = {}
if data.raw.technology["planet-discovery-vulcanus"] then prerequisites[#prerequisites+1] = "planet-discovery-vulcanus" end
if data.raw.technology["space-platform-thruster"] then prerequisites[#prerequisites+1] = "space-platform-thruster" end
for _, name in ipairs({"metallurgic-science-pack", "foundry", "lubricant", "coal-liquefaction"}) do
  if data.raw.technology[name] then prerequisites[#prerequisites+1] = name end
end
data:extend({{type="technology", name="ete-vulcanus-propulsion", icon="__experimental-thruster-engine-ering-assets__/graphics/technology/ete-vulcanus-propulsion.png", icon_size=256, prerequisites=prerequisites, effects=effects, unit={count=3500, ingredients={{"automation-science-pack",1},{"logistic-science-pack",1},{"chemical-science-pack",1},{"space-science-pack",1},{"metallurgic-science-pack",1}}, time=30}, order="e[ete]-Vulcanus"}})
