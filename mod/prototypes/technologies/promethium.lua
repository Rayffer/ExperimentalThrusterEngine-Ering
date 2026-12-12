local recipes = {"ete-promethium-crystal-dust", "ete-promethium-thermal-null-containment-shell", "ete-promethium-resonance-confinement-coil", "ete-promethium-bio-damper", "ete-promethium-cryo-stabilizer", "ete-promethium-resonance-core"}
local effects = {}
for _, name in ipairs(recipes) do if data.raw.recipe[name] then effects[#effects+1] = {type="unlock-recipe", recipe=name} end end
if #effects == 0 then return end
local prerequisites = {}
for _, name in ipairs({"promethium-science-pack", "ete-vulcanus-propulsion", "ete-fulgora-electrodynamics", "ete-gleba-bioadaptation", "ete-aquilo-cryogenics"}) do
  if data.raw.technology[name] then prerequisites[#prerequisites+1] = name end
end
for _, name in ipairs({"quantum-processor"}) do
  if data.raw.technology[name] then prerequisites[#prerequisites+1] = name end
end
data:extend({{type="technology", name="ete-promethium-resonance-engineering", icon="__experimental-thruster-engine-ering-assets__/graphics/technology/ete-promethium-resonance-engineering.png", icon_size=256, prerequisites=prerequisites, effects=effects, unit={count=10000, ingredients={{"automation-science-pack",1},{"logistic-science-pack",1},{"chemical-science-pack",1},{"utility-science-pack",1},{"space-science-pack",1},{"metallurgic-science-pack",1},{"electromagnetic-science-pack",1},{"agricultural-science-pack",1},{"cryogenic-science-pack",1},{"promethium-science-pack",1}}, time=60}, order="e[ete]-z[promethium]"}})
