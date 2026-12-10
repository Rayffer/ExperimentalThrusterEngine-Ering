function table.deepcopy(t) if type(t)~="table" then return t end local o={} for k,v in pairs(t) do o[k]=table.deepcopy(v) end return o end
local array=require('shared.thruster-array')
local curve=require('shared.performance-curve')
local constraints=require('shared.operating-constraints')
local graph=require('scripts.analysis-graph')
local perf=require('shared.performance')
local loadout=require('shared.loadout')
local function p(v,u,e) return {fluid_volume=v,fluid_usage=u,effectivity=e} end
local base={min=p(.1,.1,1),max=p(.8,2,.51)}
local function close(a,b) assert(math.abs(a-b)<1e-7*math.max(1,math.abs(a),math.abs(b)),tostring(a)..' != '..tostring(b)) end
assert(array.count(nil)==1 and array.count(0)==1 and array.count(65)==65 and array.count(2.9)==2 and array.count(0/0)==1)
assert(array.maximum==9007199254740991 and array.count(array.maximum+100)==array.maximum)
assert(array.parse_count('100000')==100000 and array.parse_count('9007199254740991')==array.maximum)
for _,v in ipairs({'','0','-1','1.5','1e3','9007199254740992',string.rep('9',400)}) do assert(not array.parse_count(v),v) end
assert(array.count_text(array.maximum)=='9007199254740991')
local configs={{}}
for i,a in ipairs(perf.components) do configs[#configs+1]={a.key};for j=i+1,#perf.components do configs[#configs+1]=loadout.sorted_modules(a.key,perf.components[j].key) end end
local direct,inverse,graphs=0,0,0
for _,mods in ipairs(configs) do for _,prom in ipairs({false,true}) do
 local c={min=perf.scaled_point(base.min,mods,prom,'min'),max=perf.scaled_point(base.max,mods,prom,'max')}
 for _,level in ipairs({0,1,2,3,5}) do
  for _,n in ipairs({1,4,8,64,1000,1000000,9007199254740991}) do
   local ac=array.curve(c,n);assert(ac~=c and ac.min~=c.min and ac.max~=c.max)
   local singlepeak=curve.find_peak_thrust(c,level);local peak=curve.find_peak_thrust(ac,level)
   close(peak.thrust,singlepeak.thrust*n);close(peak.consumption,singlepeak.consumption*n)
   assert(peak.attained==singlepeak.attained)
   for i=0,100 do
    local a,b=curve.evaluate(c,i/100,level),curve.evaluate(ac,i/100,level)
    close(b.thrust,a.thrust*n);close(b.consumption,a.consumption*n);close(b.total_consumption,a.total_consumption*n);close(b.fill,a.fill)
    if i==0 then assert(not b.efficiency and not b.operating) else close(b.efficiency,a.efficiency) end
    direct=direct+1
   end
   for _,mode in ipairs({'thrust','consumption'}) do
    local sm,am=constraints.prepare(c,level,mode),constraints.prepare(ac,level,mode)
    close(am.maximum,sm.maximum*n);assert(not constraints.solve(am,am.maximum+math.max(1,am.maximum*1e-6)))
    for i=0,20 do
     local t=curve.evaluate(c,i/20,level)[mode]
     local a,b=assert(constraints.solve(sm,t)),assert(constraints.solve(am,t*n))
     close(b[mode],t*n);close(b.thrust,a.thrust*n);close(b.consumption,a.consumption*n)
     if b.efficiency then close(b.efficiency,a.efficiency) end
     inverse=inverse+1
    end
    local metric=mode=='thrust' and 'consumption' or 'thrust'
    local m=graph.model({{index=1,curve=ac,constraint=am}},metric,level,mode)
    assert(m.xcap>=am.maximum and m.cap>0 and m.count==1)
    for _,path in ipairs(m.series[1].paths) do for i,v in ipairs(path) do
     assert(v.fill>=0 and v.fill<=1 and v.value>=0 and v.value<=m.cap+1e-7*math.max(1,m.cap))
     if i>1 and i<#path then close(assert(constraints.solve(am,v.fill*m.xcap))[metric],v.value) end
    end end
    graphs=graphs+1
   end
  end
 end
end end
-- Explicit 8 vs 4 budget example with identical models as a numerical control.
local eight=constraints.solve(constraints.prepare(array.curve(base,8),0,'consumption'),480)
local four=constraints.solve(constraints.prepare(array.curve(base,4),0,'consumption'),480)
close(eight.consumption,480);close(four.consumption,480)
assert(eight.thrust>four.thrust and eight.fill<four.fill)
assert(not constraints.solve(constraints.prepare(array.curve(base,8),0,'consumption'),47))
print('PASS: '..direct..' array fill points, '..inverse..' inverse array points, '..graphs..' array constraint graphs; count bounds, total flow/thrust and unchanged effectivity')
