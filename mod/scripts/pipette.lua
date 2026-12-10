-- Keep native placement alternatives for undo/redo, but make the smart
-- pipette pick the actual engineered design instead of its base supply item.
local M = {}

-- Shared native cursor selection. The configured item is only a ghost, never
-- a real stack. Return any held stack/blueprint via Factorio's clear action.
function M.select_ghost(player,name,quality)
  if not (player and player.valid) then return false end
  local item=prototypes.item[name]
  if not item or not item.place_result or item.place_result.name~=name then return false end
  local stack=player.cursor_stack
  if (stack and stack.valid_for_read) or player.cursor_record then
    if not player.clear_cursor() then return false end
  end
  player.cursor_ghost={name=name,quality=quality}
  local actual=player.cursor_ghost
  return actual~=nil and actual.name.name==name and actual.quality.name==quality
end

function M.on_player_pipette(event)
  if not event.item or event.item.name ~= "thruster" then return end
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end
  local entity = player.selected
  if not (entity and entity.valid and entity.surface.platform) then return end

  local name
  if entity.type == "thruster" then
    name = entity.name
  elseif entity.type == "entity-ghost" and entity.ghost_type == "thruster" then
    name = entity.ghost_name
  end
  if not name or name:sub(1, 13) ~= "ete-thruster-" then return end
  local item = prototypes.item[name]
  if not item or not item.place_result or item.place_result.name ~= name then return end

  -- Only redirect a vanilla thruster actually picked by the native pipette.
  -- Do not overwrite another mod's cursor, a blueprint or unrelated item.
  if player.cursor_record then return end
  local stack = player.cursor_stack
  if stack and stack.valid_for_read then
    if stack.name ~= "thruster" then return end
  else
    local ghost = player.cursor_ghost
    if not ghost or not ghost.name or ghost.name.name ~= "thruster" then return end
  end

  -- A ghost, not a free configured item: existing construction/payment
  -- handlers remain responsible for consuming the engine and subsystems.
  local quality = entity.quality.name
  if M.select_ghost(player,name,quality) then
    log("[ETE pipette] thruster -> " .. name .. " quality=" .. quality)
  else
    log("[ETE pipette] skipped: configured cursor ghost could not be selected")
  end
end

return M
