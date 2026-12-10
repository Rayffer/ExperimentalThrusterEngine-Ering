-- Run from the mod root with Lua 5.2+:
-- lua /path/to/performance-curve-test.lua
local curve=require('shared.performance-curve')
local performance=require('shared.performance')
local loadout=require('shared.loadout')
local function close(a,b,tol) assert(type(a)=='number' and type(b)=='number' and math.abs(a-b)<=(tol or 1e-9)*math.max(1,math.abs(a),math.abs(b)),tostring(a)..' ~= '..tostring(b)) end
local function point(v,u,e) return {fluid_volume=v,fluid_usage=u,effectivity=e} end
local function proto(a,b) return {min_performance=a,max_performance=b} end
local function get(a,b) return assert(curve.read_curve(proto(a,b))) end
local base=proto(point(.1,.1,1),point(.8,2,.51))
local c=assert(curve.read_curve(base))
local function check(fill,level,u,e,t)
 local p=assert(curve.evaluate(c,fill,level));close(p.consumption,u);close(p.thrust,t);close(p.total_consumption,2*u);if e then close(p.efficiency,e) else assert(p.efficiency==nil and not p.operating) end
end
check(0,0,0,nil,0);check(.01,0,6,1,.6);check(.1,0,6,1,.6);check(.8,0,120,.51,6.12);check(1,5,300,.51,15.3)
check(.45,0,63,.755,4.7565)
for i,v in ipairs({1,1.3,1.6,1.9,2.2,2.5}) do close(curve.quality_factor(i-1),v) end
local peak=assert(curve.find_peak_thrust(c,0));assert(peak.attained and peak.fill>.79 and peak.fill<.8);close(peak.thrust,6.120194951664877,1e-7)
local copy=curve.read_curve(base);copy.min.fluid_usage=99;close(base.min_performance.fluid_usage,.1)
local zero=assert(curve.compare(c,c,0,0));assert(zero.thrust_delta_percent==nil and zero.consumption_delta_percent==nil and zero.efficiency_delta_pp==nil)
assert(not curve.evaluate(c,-.01,0));assert(not curve.evaluate(c,1.01,0));assert(not curve.evaluate(c,0/0,0));assert(not curve.evaluate(c,.5,-1));assert(not curve.sample(c,0));assert(not curve.sample(c,1001));assert(not curve.sample(c,2.5));assert(not curve.read_curve(nil));assert(not curve.read_curve(setmetatable({},{__index=function() error('unavailable API') end})))
assert(not curve.read_curve(proto(point(.9,1,1),point(.1,2,1))))
assert(not curve.read_curve(proto(point(.2,1,1),point(.2,2,1))))
assert(not curve.read_curve(proto(point(.1,-1,1),point(.8,2,1))))
assert(not curve.read_curve(proto(point(.1,1,0/0),point(.8,2,1))))
assert(not curve.read_curve(proto(point(.1,1,math.huge),point(.8,2,1))))
local above=get(point(.2,1,1),point(1.4,2,1));close(curve.evaluate(above,1).usage,1+(.8/1.2));close(curve.find_peak_thrust(above).fill,1)
local outside=get(point(1.2,1,1),point(1.4,2,1));close(curve.evaluate(outside,1).usage,1)
local flat=get(point(.3,1,1),point(.3,1,1));close(curve.evaluate(flat,.3).thrust,6);assert(curve.find_peak_thrust(flat).attained)
local descending=get(point(0,2,1),point(1,1,1));local limit=curve.find_peak_thrust(descending);assert(not limit.attained and limit.fill==0);close(limit.thrust,12)
local z=get(point(0,0,0),point(1,0,0));close(curve.evaluate(z,.5).thrust,0);assert(curve.find_peak_thrust(z).attained)
local configurations={{}};for i,a in ipairs(performance.components) do configurations[#configurations+1]={a.key};for j=i+1,#performance.components do configurations[#configurations+1]=loadout.sorted_modules(a.key,performance.components[j].key) end end
local function scaled(p,mods,prom,endpoint) local f=performance.multipliers(mods,prom,endpoint);return point(p.fluid_volume*f.volume,p.fluid_usage*f.usage,p.effectivity*f.efficiency) end
local designs,quality_cases,samples=0,0,0
for _,mods in ipairs(configurations) do for _,prom in ipairs({false,true}) do
 local a=scaled(base.min_performance,mods,prom,'min');local b=scaled(base.max_performance,mods,prom,'max');local p=proto(a,b);local actual=assert(curve.read_curve(p));designs=designs+1
 for _,level in ipairs({0,1,2,3,5}) do
  quality_cases=quality_cases+1;local q=curve.quality_factor(level)
  local current=curve.endpoint_stats(p,mods,prom,curve.reference_curve(base),q)
  close(current.thrust,6*b.fluid_usage*b.effectivity*q);close(current.min_thrust,6*a.fluid_usage*a.effectivity*q)
  local theoretical=curve.find_peak_thrust(actual,level);assert(theoretical.attained)
  local previous=-1
  for _,sample in ipairs(curve.sample(actual,100,level)) do
   samples=samples+1;assert(sample.fill>previous);previous=sample.fill;assert(sample.thrust<=theoretical.thrust+1e-8)
   local comp=curve.compare(c,actual,sample.fill,level);close(comp.target.thrust,sample.thrust)
   if sample.fill>0 then close(sample.thrust,.1*sample.consumption*sample.efficiency) end
  end
  for j=0,1000 do assert(curve.evaluate(actual,j/1000,level).thrust<=theoretical.thrust+1e-8) end
  local at_min=curve.evaluate(actual,a.fluid_volume,level);close(at_min.thrust,current.min_thrust)
  if b.fluid_volume<=1 then close(curve.evaluate(actual,b.fluid_volume,level).thrust,current.thrust) end
 end
end end
assert(designs==22 and quality_cases==110)
print(string.format('PASS: %d designs (21 ETE + vanilla), %d design/quality cases, %d sampled points; 110110 dense peak checks; edge cases and known vanilla values.',designs,quality_cases,samples))
