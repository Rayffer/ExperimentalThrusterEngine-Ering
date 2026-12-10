-- Homogeneous arrays: N identical thrusters at the same quality and fill.
-- This is an analysis-only equivalent curve, never a gameplay prototype.
-- Factorio Lua uses doubles: 2^53-1 is the last safe integer for unit steps.
-- This is a numerical guard, not a gameplay or array-size limit.
local M={minimum=1,maximum=9007199254740991}
function M.valid_count(n)
  return type(n)=="number" and n>=M.minimum and n<=M.maximum and n%1==0
end
function M.parse_count(text)
  if type(text)~="string" or not text:match("^%d+$") then return nil end
  local n=tonumber(text)
  if M.valid_count(n) then return n end
end
function M.count_text(n) return string.format("%.0f",n) end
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
