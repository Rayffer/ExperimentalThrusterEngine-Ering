-- Track only engines with ETE state. Native destruction notifications survive
-- save/load, including destroy() without raise_destroy and surface deletion.
-- Store IDs only; do not retain an extra LuaEntity or scan installed engines.
local M={}
function M.track(entity)
  local unit=entity.unit_number
  if not unit then return end
  storage.ete_lifecycle_by_unit=storage.ete_lifecycle_by_unit or {}
  storage.ete_lifecycle_by_registration=storage.ete_lifecycle_by_registration or {}
  if storage.ete_lifecycle_by_unit[unit] then return end
  local registration=script.register_on_object_destroyed(entity)
  storage.ete_lifecycle_by_unit[unit]=registration
  storage.ete_lifecycle_by_registration[registration]=unit
end
function M.forget(unit)
  local by_unit=storage.ete_lifecycle_by_unit
  local registration=by_unit and by_unit[unit]
  if not registration then return end
  by_unit[unit]=nil
  storage.ete_lifecycle_by_registration[registration]=nil
end
function M.take(registration)
  local by_registration=storage.ete_lifecycle_by_registration
  local unit=by_registration and by_registration[registration]
  if unit then M.forget(unit) end
  return unit
end
function M.reset_index()
  -- Native registrations are idempotent and persist through save/load. Rebuild
  -- the local indexes only on configuration change, not on_load or on_tick.
  storage.ete_lifecycle_by_unit={}
  storage.ete_lifecycle_by_registration={}
end
return M
