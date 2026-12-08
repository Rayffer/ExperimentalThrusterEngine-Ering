local recipes = {"ete-holmium-winding", "ete-dielectric-capacitor", "ete-phase-controller", "ete-fulgora-induction-coil"}
local effects = {}
for _, name in ipairs(recipes) do if data.raw.recipe[name] then effects[#effects+1] = {type="unlock-recipe", recipe=name} end end
if #effects == 0 then return end
local prerequisites = {}
if data.raw.technology["planet-discovery-fulgora"] then prerequisites[#prerequisites+1] = "planet-discovery-fulgora" end
if data.raw.technology["space-platform-thruster"] then prerequisites[#prerequisites+1] = "space-platform-thruster" end
for _, name in ipairs({"electromagnetic-science-pack", "electromagnetic-plant", "lightning-collector"}) do
  if data.raw.technology[name] then prerequisites[#prerequisites+1] = name end
end
data:extend({{type="technology", name="ete-fulgora-electrodynamics", icon="__experimental-thruster-engine-ering-assets__/graphics/technology/ete-fulgora-electrodynamics.png", icon_size=256, prerequisites=prerequisites, effects=effects, unit={count=3500, ingredients={{"automation-science-pack",1},{"logistic-science-pack",1},{"chemical-science-pack",1},{"space-science-pack",1},{"electromagnetic-science-pack",1}}, time=30}, order="e[ete]-Fulgora"}})
