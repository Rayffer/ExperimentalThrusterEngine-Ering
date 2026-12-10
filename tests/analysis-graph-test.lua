function table.deepcopy(t) if type(t)~="table" then return t end local o={} for k,v in pairs(t) do o[k]=table.deepcopy(v) end return o end
local graph=require('scripts.analysis-graph')
local curve=require('shared.performance-curve')
local perf=require('shared.performance')
local loadout=require('shared.loadout')
local function point(v,u,e) return {fluid_volume=v,fluid_usage=u,effectivity=e} end
local base={min=point(.1,.1,1),max=point(.8,2,.51)}
local function at(model,x,y)
 local runs=model.columns[x+1];local total=0
 for i=1,#runs,2 do total=total+runs[i+1];if total>=y then return runs[i] end end
 error('missing pixel')
end
local function y(v,cap) return math.floor(graph.bottom-(v/cap)*(graph.bottom-graph.top)+.5) end
local function check(model)
 assert(#model.columns==101 and model.cap>0)
 for _,r in ipairs(model.columns) do
  local total=0;assert(#r%2==0)
  for i=1,#r,2 do assert(r[i+1]>0 and r[i+1]%1==0);assert(r[i]=='background' or r[i]=='grid' or r[i]:match('^series%-[1-4]$'));total=total+r[i+1] end
  assert(total==graph.height)
 end
end
for _,metric in ipairs(graph.metrics) do
 local m=graph.model({{name='vanilla',index=1,curve=base}},metric,0);check(m);assert(m.count==1)
 for x=1,100 do local p=curve.evaluate(base,x/100,0);local v=p[metric]*(metric=='efficiency' and 100 or 1);assert(at(m,x,y(v,m.cap))=='series-1',metric..':'..x) end
 if metric=='efficiency' then for i=1,graph.height do assert(not at(m,0,i):match('series')) end
 else assert(at(m,0,graph.bottom)=='series-1');assert(not at(m,0,graph.bottom-4):match('series')) end
 local same=graph.model({{index=1,curve=base},{index=2,curve=base},{index=3,curve=base},{index=4,curve=base}},metric,0);check(same)
 for x=1,100 do local p=curve.evaluate(base,x/100,0);local v=p[metric]*(metric=='efficiency' and 100 or 1);assert(at(same,x,y(v,same.cap))=='series-'..(x%4+1)) end
 local missing=graph.model({{index=1},{index=3,curve=base}},metric,5);check(missing);assert(missing.count==1);local p=curve.evaluate(base,.5,5);assert(at(missing,50,y(p[metric]*(metric=='efficiency' and 100 or 1),missing.cap))=='series-3')
 assert(graph.model({},metric,0).count==0)
end
local configs={{}};for i,a in ipairs(perf.components) do configs[#configs+1]={a.key};for j=i+1,#perf.components do configs[#configs+1]=loadout.sorted_modules(a.key,perf.components[j].key) end end
local cases=0
for _,mods in ipairs(configs) do for _,prom in ipairs({false,true}) do
 local c={min=perf.scaled_point(base.min,mods,prom,'min'),max=perf.scaled_point(base.max,mods,prom,'max')}
 for _,level in ipairs({0,1,2,3,5}) do for _,metric in ipairs(graph.metrics) do
  local m=graph.model({{index=1,curve=c}},metric,level);check(m)
  for x=1,100 do local p=assert(curve.evaluate(c,x/100,level));local v=p[metric]*(metric=='efficiency' and 100 or 1);assert(v<=m.cap+1e-8);assert(at(m,x,y(v,m.cap))=='series-1') end
  cases=cases+1
 end end
end end
assert(cases==330)
local sprites={};data={extend=function(self,list) for _,s in ipairs(list) do assert(not sprites[s.name]);sprites[s.name]=s;assert(s.filename=="__core__/graphics/white-square.png" and s.width==10 and s.height==10 and s.tint.a==1) end end}
assert(loadfile('prototypes/analysis-graph.lua'))();local n=0;for _ in pairs(sprites) do n=n+1 end;assert(n==7)
for i,c in ipairs(graph.colors) do local t=sprites['ete-analysis-plot-series-'..i].tint;assert(t.r==c[1] and t.g==c[2] and t.b==c[3]) end
print('PASS: 330 design/quality/metric charts, 33000 plotted sample positions, run lengths, zero discontinuity, overlapping colours, unavailable series, 7 palette sprites')
