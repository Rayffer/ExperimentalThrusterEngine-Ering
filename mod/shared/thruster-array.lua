-- Homogeneous arrays: N identical thrusters at the same quality and fill.
-- This is an analysis-only equivalent curve, never a gameplay prototype.
local M={minimum=1,maximum=64}
function M.count(n)
  if type(n)~="number" or n~=n or n==math.huge or n==-math.huge then return 1 end
  return math.max(M.minimum,math.min(M.maximum,math.floor(n)))
end
function M.curve(c,n)
  if not c then return nil end
  n=M.count(n)
  local function endpoint(p)
    return {fluid_volume=p.fluid_volume,fluid_usage=p.fluid_usage*n,effectivity=p.effectivity}
  end
  return {min=endpoint(c.min),max=endpoint(c.max)}
end
return M
