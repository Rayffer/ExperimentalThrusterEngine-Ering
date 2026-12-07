-- Experimental 0.5.16 native fast-replace integration. Keep other mods untouched.
local thrusters=data.raw.thruster or {}
local base=thrusters.thruster
if base then
  local group=base.fast_replaceable_group
  if not group or group=="" then group="ete-thruster-native-replacement" end
  base.fast_replaceable_group=group
  for name,entity in pairs(thrusters) do
    if name:find("ete-thruster-",1,true)==1 then
      entity.fast_replaceable_group=group
      entity.next_upgrade=nil
    end
  end
end
