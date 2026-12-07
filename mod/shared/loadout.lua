-- Canonical loadout identifiers shared by data and runtime stages.
-- No access to storage, game, or Factorio API objects during module loading.
local M={}
local COMPONENTS, COMPONENT_ITEMS = {}, {}
for _, component in ipairs(require("shared.performance").components) do
  COMPONENTS[#COMPONENTS+1]=component.key
  COMPONENT_ITEMS[component.key]=component.item
end
M.components=COMPONENTS
M.component_items=COMPONENT_ITEMS
M.prom_item="ete-promethium-resonance-core"

function M.sorted_modules(a, b)
  local result = {}
  if a and a ~= "none" then result[#result + 1] = a end
  if b and b ~= "none" and b ~= a then result[#result + 1] = b end
  table.sort(result)
  return result
end

-- Factorio's Lua runtime does not provide table.deepcopy by default.
-- Module loadouts are flat arrays of prototype-name strings, so a shallow
-- array copy is sufficient and avoids sharing the clipboard's table.
function M.copy_modules(modules)
  local result = {}
  for i, module in ipairs(modules or {}) do
    result[i] = module
  end
  return result
end

function M.variant_name(modules, promethium)
  if #modules == 0 and not promethium then return "thruster" end
  local name = "ete-thruster"
  for _, module in ipairs(modules) do name = name .. "-" .. module end
  if promethium then name = name .. "-promethium" end
  return name
end

function M.get_loadout(entity)
  -- The installed configuration is encoded in the actual entity prototype.
  -- Read it directly, even if an old cached loadout exists (e.g. after rebuilding).
  -- A configured thruster item retains its prototype name when mined/rebuilt.
  local modules = {}
  for _, key in ipairs(COMPONENTS) do
    if string.find(entity.name, key, 1, true) then modules[#modules + 1] = key end
  end
  table.sort(modules)
  return {modules = modules, promethium = string.find(entity.name, "-promethium", 1, true) ~= nil}
end

function M.component_key_from_item(item_name)
  for key, item in pairs(COMPONENT_ITEMS) do
    if item == item_name then return key end
  end
  return nil
end

-- Resolve only ETE tags; prototype availability is supplied by the caller.
function M.tagged_loadout(tags, exists)
  if not (tags and (tags.ete_modules or tags.ete_promethium)) then return nil end
  local modules,seen={},{}
  if type(tags.ete_modules)=="table" then
    for _,key in ipairs(tags.ete_modules) do
      if COMPONENT_ITEMS[key] and not seen[key] and #modules<2 then
        modules[#modules+1]=key; seen[key]=true
      end
    end
  end
  table.sort(modules)
  local promethium=tags.ete_promethium==true
  if #modules==0 and not promethium then return nil end
  if not exists(M.variant_name(modules,promethium)) then return nil end
  return {modules=modules,promethium=promethium}
end

return M
