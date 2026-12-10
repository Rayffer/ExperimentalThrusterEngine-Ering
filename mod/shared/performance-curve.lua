-- E02: theoretical, steady-state performance of a thruster.
-- No access to game, storage, GUI or mutable Factorio objects at module load.
local performance = require("shared.performance")
local M = {}
local fields = {"fluid_volume", "fluid_usage", "effectivity"}
local reference_points = {
  min = {fluid_volume=0.1, fluid_usage=0.1, effectivity=1},
  max = {fluid_volume=0.8, fluid_usage=2, effectivity=0.51}
}
local function safe_get(object, key)
  if not object then return nil end
  local ok, value = pcall(function() return object[key] end)
  if ok then return value end
end
local function finite(n)
  return type(n)=="number" and n==n and n~=math.huge and n~=-math.huge
end
local function clamp(n, lo, hi) return math.max(lo, math.min(hi,n)) end

-- Quality is the actual LuaQualityPrototype.level, not its position in a list.
-- Retain the existing normal-quality fallback for legacy endpoint displays.
function M.quality_factor(level)
  return 1+0.3*(type(level)=="number" and level or 0)
end

-- Legacy endpoint display adapter: preserve the 1.0.5 fallback behaviour exactly.
-- The new simulator deliberately uses the strict reader below instead.
function M.endpoint_values(proto, endpoint, fallback)
  local point=safe_get(proto,endpoint.."_performance")
  local result={}
  for _,stat in ipairs(fields) do
    local value=safe_get(point,stat)
    result[stat]=type(value)=="number" and value>0 and value or fallback[stat]
  end
  return result
end
function M.reference_curve(proto)
  return {min=M.endpoint_values(proto,"min",reference_points.min),
          max=M.endpoint_values(proto,"max",reference_points.max)}
end
function M.endpoint_stats(proto, modules, prom, reference, quality_factor)
  local result={}
  for _,endpoint in ipairs({"min","max"}) do
    local base=reference[endpoint]
    local f=performance.multipliers(modules,prom,endpoint)
    local p=M.endpoint_values(proto,endpoint,{fluid_volume=base.fluid_volume*f.volume,fluid_usage=base.fluid_usage*f.usage,effectivity=base.effectivity*f.efficiency})
    local prefix=endpoint=="min" and "min_" or ""
    result[prefix.."volume"]=p.fluid_volume
    result[prefix.."usage"]=p.fluid_usage/base.fluid_usage
    result[prefix.."efficiency"]=p.effectivity/base.effectivity
    result[prefix.."thrust"]=6*p.fluid_usage*p.effectivity*quality_factor
  end
  return result
end

local function validate(curve)
  if type(curve)~="table" then return nil,"missing-curve" end
  for _,endpoint in ipairs({"min","max"}) do
    local p=curve[endpoint]
    if type(p)~="table" then return nil,"missing-"..endpoint end
    for _,field in ipairs(fields) do
      local v=p[field]
      if not finite(v) or v<0 then return nil,"invalid-"..endpoint.."-"..field end
    end
  end
  local a,b=curve.min,curve.max
  if b.fluid_volume<a.fluid_volume then return nil,"reversed-thresholds" end
  -- A discontinuous step at coincident thresholds has unspecified boundary
  -- semantics in the API docs. Refuse to invent an exact result for it.
  if b.fluid_volume==a.fluid_volume and
     (a.fluid_usage~=b.fluid_usage or a.effectivity~=b.effectivity) then
    return nil,"ambiguous-equal-thresholds"
  end
  return true
end

-- Strict snapshot of final runtime prototype data. Preserve genuine zero values
-- and thresholds above 1; never manufacture a curve from reference defaults.
function M.read_curve(proto)
  local curve={}
  for _,endpoint in ipairs({"min","max"}) do
    local p=safe_get(proto,endpoint.."_performance")
    if not p then return nil,"missing-"..endpoint end
    local copy={}
    for _,field in ipairs(fields) do copy[field]=safe_get(p,field) end
    curve[endpoint]=copy
  end
  local ok,err=validate(curve)
  if not ok then return nil,err end
  return curve
end

local function check(curve,level)
  local ok,err=validate(curve)
  if not ok then return nil,err end
  if level==nil then level=0 end
  if not finite(level) or level<0 then return nil,"invalid-quality-level" end
  return M.quality_factor(level)
end

-- fill is the fraction [0,1] of the less-full propellant buffer.
-- Results assume the engine is operating and both fluids meet its requirements.
-- Consumption is units/second PER fluid. Efficiency is a factor, not a percent.
local function operating_point(curve,fill,q,allow_zero_limit)
  if fill==0 and not allow_zero_limit then
    return {fill=0,usage=0,consumption=0,total_consumption=0,thrust=0,efficiency=nil,operating=false}
  end
  local a,b=curve.min,curve.max
  local span=b.fluid_volume-a.fluid_volume
  local t=span==0 and 0 or clamp((fill-a.fluid_volume)/span,0,1)
  local u=a.fluid_usage+(b.fluid_usage-a.fluid_usage)*t
  local e=a.effectivity+(b.effectivity-a.effectivity)*t
  local consumption=60*u*q
  return {fill=fill,usage=u,consumption=consumption,total_consumption=2*consumption,
    efficiency=e,thrust=6*u*e*q,operating=fill>0}
end
function M.evaluate(curve,fill,level)
  local q,err=check(curve,level)
  if not q then return nil,err end
  if not finite(fill) or fill<0 or fill>1 then return nil,"invalid-fill" end
  return operating_point(curve,fill,q)
end

-- Positive-side limit, distinct from the stopped point at fill=0.
function M.running_limit(c,level)
  local q,err=check(c,level)
  if not q then return nil,err end
  return operating_point(c,0,q,true)
end

-- Exact maximum of the product of two piecewise-linear curves, not a sampled
-- approximation. Include the stationary point of the quadratic on the ramp.
function M.find_peak_thrust(curve,level)
  local q,err=check(curve,level)
  if not q then return nil,err end
  local a,b=curve.min,curve.max
  local best=operating_point(curve,0,q); best.attained=true
  local function consider(fill,limit)
    if fill<0 or fill>1 then return end
    local p=operating_point(curve,fill,q,limit)
    p.attained=not limit
    if p.thrust>best.thrust or (p.thrust==best.thrust and p.attained and not best.attained) then best=p end
  end
  consider(1)
  consider(a.fluid_volume)
  consider(b.fluid_volume)
  -- The mathematical right-limit at zero may be a supremum, not an actual
  -- achievable operating point. Represent that distinction explicitly.
  consider(0,true)
  local span=b.fluid_volume-a.fluid_volume
  if span>0 then
    local du=b.fluid_usage-a.fluid_usage
    local de=b.effectivity-a.effectivity
    if du*de<0 then
      local t=-(du*a.effectivity+de*a.fluid_usage)/(2*du*de)
      if t>0 and t<1 then consider(a.fluid_volume+t*span) end
    end
  end
  return best
end

-- Uniform sampling plus exact breakpoints and the attainable peak. No claim
-- of continuous operation across fill=0; renderers should show the off point
-- separately from the positive-fill curve.
function M.sample(curve,intervals,level)
  local q,err=check(curve,level)
  if not q then return nil,err end
  intervals=intervals or 100
  if not finite(intervals) or intervals%1~=0 or intervals<1 or intervals>1000 then
    return nil,"invalid-sample-count"
  end
  local fills,seen={},{}
  local function add(f)
    if f>=0 and f<=1 and not seen[f] then seen[f]=true; fills[#fills+1]=f end
  end
  for i=0,intervals do add(i/intervals) end
  add(curve.min.fluid_volume);add(curve.max.fluid_volume)
  local peak=M.find_peak_thrust(curve,level)
  if peak.attained then add(peak.fill) end
  table.sort(fills)
  local points={}
  for _,f in ipairs(fills) do points[#points+1]=operating_point(curve,f,q) end
  return points
end

-- Compare at the SAME fill and quality. Percentage deltas are undefined for a
-- zero reference. Efficiency delta is expressed in percentage points.
function M.compare(reference,target,fill,level)
  local a,err=M.evaluate(reference,fill,level)
  if not a then return nil,err end
  local b,why=M.evaluate(target,fill,level)
  if not b then return nil,why end
  local function relative(x,y) if x~=0 then return (y/x-1)*100 end end
  return {reference=a,target=b,thrust_delta=b.thrust-a.thrust,
    thrust_delta_percent=relative(a.thrust,b.thrust),
    consumption_delta=b.consumption-a.consumption,
    consumption_delta_percent=relative(a.consumption,b.consumption),
    efficiency_delta_pp=a.efficiency and b.efficiency and (b.efficiency-a.efficiency)*100 or nil}
end
return M
