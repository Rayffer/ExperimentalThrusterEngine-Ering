local performance=require("shared.performance")
local curve=require("shared.performance-curve")
local loadout=require("shared.loadout")
local function safe_get(object, key)
  if not object then return nil end
  local ok, value = pcall(function() return object[key] end)
  if ok then return value end
  return nil
end

local REFERENCE_POINTS={min={fluid_volume=0.1,fluid_usage=0.1,effectivity=1},max={fluid_volume=0.8,fluid_usage=2,effectivity=0.51}}
local function endpoint_values(proto, endpoint, fallback)
  local point=safe_get(proto,endpoint.."_performance")
  local result={}
  for _,stat in ipairs({"fluid_volume","fluid_usage","effectivity"}) do
    local value=safe_get(point,stat)
    result[stat]=type(value)=="number" and value>0 and value or fallback[stat]
  end
  return result
end
local function read_performance(proto, modules, prom, reference, quality_factor)
  local result={}
  for _,endpoint in ipairs({"min","max"}) do
    local base=reference[endpoint]
    local f=performance.multipliers(modules,prom,endpoint)
    local p=endpoint_values(proto,endpoint,{fluid_volume=base.fluid_volume*f.volume,fluid_usage=base.fluid_usage*f.usage,effectivity=base.effectivity*f.efficiency})
    local prefix=endpoint=="min" and "min_" or ""
    result[prefix.."volume"]=p.fluid_volume
    result[prefix.."usage"]=p.fluid_usage/base.fluid_usage
    result[prefix.."efficiency"]=p.effectivity/base.effectivity
    result[prefix.."thrust"]=6*p.fluid_usage*p.effectivity*quality_factor
  end
  return result
end

local function equal(a,b) for k,v in pairs(a) do if type(v)=='table' then equal(v,b[k]) else assert(v==b[k],k..': '..tostring(v)..' ~= '..tostring(b[k])) end end; for k in pairs(b) do assert(a[k]~=nil) end end
local configs={{}};for i,a in ipairs(performance.components) do configs[#configs+1]={a.key};for j=i+1,#performance.components do configs[#configs+1]=loadout.sorted_modules(a.key,performance.components[j].key) end end
local n=0
for _,base in ipairs({{}, {min_performance={fluid_volume=.11,fluid_usage=.33,effectivity=2.1},max_performance={fluid_volume=.99,fluid_usage=6,effectivity=.37}}, {min_performance={fluid_volume=0,fluid_usage=-2,effectivity=0},max_performance={fluid_volume='invalid'}},setmetatable({},{__index=function() error('unavailable API') end})}) do
 local ref={min=endpoint_values(base,'min',REFERENCE_POINTS.min),max=endpoint_values(base,'max',REFERENCE_POINTS.max)}
 equal(ref,curve.reference_curve(base))
 for _,mods in ipairs(configs) do for _,prom in ipairs({false,true}) do for _,level in ipairs({0,1,2,3,5}) do
  local f1=performance.multipliers(mods,prom,'min');local f2=performance.multipliers(mods,prom,'max')
  local function scale(p,f) return {fluid_volume=p.fluid_volume*f.volume,fluid_usage=p.fluid_usage*f.usage,effectivity=p.effectivity*f.efficiency} end
  local proto={min_performance=scale(ref.min,f1),max_performance=scale(ref.max,f2)}
  for _,p in ipairs({proto,{}, {min_performance={fluid_usage=0}},setmetatable({},{__index=function() error('unavailable API') end})}) do
   equal(read_performance(p,mods,prom,ref,1+0.3*level),curve.endpoint_stats(p,mods,prom,ref,curve.quality_factor(level)));n=n+1
  end
 end end end
end
print('PASS: '..n..' exact comparisons to original 1.0.5 endpoint statistics, including compatibility fallbacks.')
