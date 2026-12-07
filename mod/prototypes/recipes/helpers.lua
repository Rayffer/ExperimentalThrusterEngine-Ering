local function exists_item(name)
  for _, group in pairs(data.raw) do
    local p = group[name]
    if p and p.stack_size then return true end
  end
  return false
end

local function add_recipe(recipe)
  local product = assert(data.raw.item[recipe.results[1].name], "[ETE] Missing product: " .. recipe.name)
  for _, ingredient in ipairs(recipe.ingredients) do
    local exists
    if ingredient.type == "fluid" then
      exists = data.raw.fluid and data.raw.fluid[ingredient.name]
    else
      exists = exists_item(ingredient.name)
    end
    assert(exists, "[ETE] Missing ingredient " .. ingredient.name .. " for " .. recipe.name)
  end
  for _, category in ipairs(recipe.categories) do
    assert(data.raw["recipe-category"][category], "[ETE] Missing recipe category " .. category .. " for " .. recipe.name)
  end
  recipe.subgroup = product.subgroup
  recipe.order = product.order
  recipe.main_product = product.name
  recipe.localised_description = {"item-description." .. product.name}
  recipe.hidden = false
  recipe.hide_from_player_crafting = false
  if product.icons then
    recipe.icons = table.deepcopy(product.icons)
  else
    recipe.icon = product.icon
  end
  recipe.icon_size = product.icon_size
  data:extend({recipe})
end

return {add_recipe=add_recipe}
