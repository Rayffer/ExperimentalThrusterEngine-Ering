-- Shared research identifiers for the bench and native Tips and Tricks.
local M = {}
local loadout = require("shared.loadout")
M.technologies = {
  "ete-vulcanus-propulsion",
  "ete-fulgora-electrodynamics",
  "ete-gleba-bioadaptation",
  "ete-aquilo-cryogenics",
  "ete-promethium-resonance-engineering"
}

-- Research is force-specific; no cached unlock or fixed planet order.
function M.is_unlocked(force)
  if not force then return false end
  for _, name in ipairs(M.technologies) do
    local technology = force.technologies[name]
    if technology and technology.researched then return true end
  end
  return false
end

-- Each subsystem is independently unlocked by its own research.
M.component_technologies = {
  ["vulcanus-combustion-liner"] = M.technologies[1],
  ["fulgora-induction-coil"] = M.technologies[2],
  ["gleba-bioadaptive-lattice"] = M.technologies[3],
  ["aquilo-cryogenic-regulator"] = M.technologies[4]
}
M.core_technology = M.technologies[5]
function M.has_technology(force, name)
  local tech = force and name and force.technologies[name]
  return tech ~= nil and tech.researched == true
end
function M.item_technology(item)
  if item == "ete-promethium-resonance-core" then return M.core_technology end
  local key = item and loadout.component_key_from_item(item)
  return key and M.component_technologies[key] or nil
end
function M.item_unlocked(force, item)
  return M.has_technology(force, M.item_technology(item))
end
function M.missing_technology(force, modules, promethium)
  for _, key in ipairs(modules) do
    local name = M.component_technologies[key]
    if not name or not M.has_technology(force, name) then return name or M.technologies[1] end
  end
  if promethium and not M.has_technology(force, M.core_technology) then return M.core_technology end
end
return M
