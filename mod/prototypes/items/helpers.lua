local function find_item(name)
  for _, group in pairs(data.raw) do
    local p = group[name]
    if p and p.stack_size then return p end
  end
end

local function make_component_item(name, source, order, visible, stack_size, subgroup, custom_icon)
  assert(source, "[ETE] Missing icon source for " .. name)
  local item = {
    type = "item", name = name, stack_size = stack_size or 100,
    subgroup = subgroup or "intermediate-product", order = order,
    hidden = false, hidden_in_factoriopedia = not visible
  }
  -- Recovered engineering subsystems are valuable cargo on space platforms.
  if subgroup == "ete-thruster-components" then
    item.moved_to_hub_when_building = true
  end
  if custom_icon then
    item.icon = "__experimental-thruster-engine-ering-assets__/graphics/icons/" .. custom_icon
    item.icon_size = 64
  elseif source.icons then
    item.icons = table.deepcopy(source.icons)
    item.icon_size = source.icon_size or 64
  else
    item.icon = source.icon
    item.icon_size = source.icon_size or 64
  end
  return item
end

local function add_item(name, icon_name, order, stack_size, visible, subgroup, custom_icon)
  local source = assert(find_item(icon_name), "[ETE] Missing vanilla icon item: " .. icon_name)
  data:extend({make_component_item(name, source, order, visible ~= false, stack_size, subgroup, custom_icon)})
end

return {find_item=find_item, make_component_item=make_component_item, add_item=add_item}
