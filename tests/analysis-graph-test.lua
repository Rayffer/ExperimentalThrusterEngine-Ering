function table.deepcopy(t) if type(t)~="table" then return t end local o={} for k,v in pairs(t) do o[k]=table.deepcopy(v) end return o end
local graph=require('scripts.analysis-graph')
local curve=require('shared.performance-curve')
local perf=require('shared.performance')
local loadout=require('shared.loadout')
local function point(v,u,e) return {fluid_volume=v,fluid_usage=u,effectivity=e} end
local base={min=point(.1,.1,1),max=point(.8,2,.51)}
local function check(model)
 assert(model.cap>0 and model.divisions>=2 and model.divisions<=5)
 for _,series in ipairs(model.series) do
  local previous=-1
  for _,p in ipairs(series.values) do
    assert(p.fill>=0 and p.fill<=1 and p.fill>previous and p.value>=0 and p.value<=model.cap+1e-8)
    local x,y=graph.xy(p.fill,p.value,model.cap);local b=graph.bounds
    assert(x>=b.left and x<=b.right and y>=b.top-1e-8 and y<=b.bottom+1e-8)
    previous=p.fill
  end
 end
end
for _,metric in ipairs(graph.metrics) do
 local m=graph.model({{name='vanilla',index=1,curve=base}},metric,0);check(m);assert(m.count==1)
 local s=m.series[1];assert(s.values[1].fill==0 and s.values[1].value>0)
 if metric=='efficiency' then assert(s.off==nil) else assert(s.off==0) end
 local same=graph.model({{index=1,curve=base},{index=2,curve=base},{index=3,curve=base},{index=4,curve=base}},metric,0);check(same);assert(same.count==4)
 local missing=graph.model({{index=1},{index=3,curve=base}},metric,5);check(missing);assert(missing.count==1 and missing.series[1].index==3)
 assert(graph.model({},metric,0).count==0)
end
local configs={{}};for i,a in ipairs(perf.components) do configs[#configs+1]={a.key};for j=i+1,#perf.components do configs[#configs+1]=loadout.sorted_modules(a.key,perf.components[j].key) end end
local cases=0
for _,mods in ipairs(configs) do for _,prom in ipairs({false,true}) do
 local c={min=perf.scaled_point(base.min,mods,prom,'min'),max=perf.scaled_point(base.max,mods,prom,'max')}
 for _,level in ipairs({0,1,2,3,5}) do for _,metric in ipairs(graph.metrics) do
  local m=graph.model({{index=1,curve=c}},metric,level);check(m)
  for _,p in ipairs(m.series[1].values) do if p.fill>0 then local exact=assert(curve.evaluate(c,p.fill,level));local v=exact[metric]*(metric=='efficiency' and 100 or 1);assert(math.abs(p.value-v)<1e-8) end end
  cases=cases+1
 end end
end end
assert(cases==330)
print('PASS: 330 design/quality/metric models, exact sampled values, bounds, zero discontinuity and unavailable series')
