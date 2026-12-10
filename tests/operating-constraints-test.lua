function table.deepcopy(t) if type(t)~="table" then return t end local o={} for k,v in pairs(t) do o[k]=table.deepcopy(v) end return o end
local c=require('shared.performance-curve')
local op=require('shared.operating-constraints')
local graph=require('scripts.analysis-graph')
local perf=require('shared.performance')
local loadout=require('shared.loadout')
local function p(v,u,e) return {fluid_volume=v,fluid_usage=u,effectivity=e} end
local base={min=p(.1,.1,1),max=p(.8,2,.51)}
local function close(a,b) assert(math.abs(a-b)<1e-7*math.max(1,math.abs(a),math.abs(b)),tostring(a)..' != '..tostring(b)) end
local flow=op.prepare(base,0,'consumption');local thrust=op.prepare(base,0,'thrust')
assert(not op.solve(flow,5.99) and not op.solve(flow,120.01));assert(not op.solve(thrust,.59) and not op.solve(thrust,6.121))
assert(op.solve(flow,0).fill==0 and op.solve(thrust,0).thrust==0)
local f=assert(op.solve(flow,60));close(f.consumption,60);close(f.fill,.1+.7*.9/1.9)
local peak=c.find_peak_thrust(base,0);local t=assert(op.solve(thrust,peak.thrust));close(t.thrust,peak.thrust)
-- Two roots near vanilla's peak: choose the lower flow branch.
local t2=assert(op.solve(thrust,6.12));assert(t2.fill<.8 and t2.consumption<120);close(t2.thrust,6.12)
-- A low-thrust high-fill branch exists below the running start. No line
-- may bridge its discontinuous change to the cheaper low-fill branch.
local nonmono={min=p(.1,1,1),max=p(.9,2,.1)}
local m=op.prepare(nonmono,0,'thrust');assert(op.solve(m,3).fill>.5);assert(op.solve(m,6).fill<=.1)
local gm=graph.model({{index=1,curve=nonmono}},'consumption',0,'thrust')
assert(#gm.series[1].paths>=2)
for _,path in ipairs(gm.series[1].paths) do
 for i=2,#path-1 do local v=assert(op.solve(m,path[i].fill*gm.xcap));close(v.consumption,path[i].value) end
end
-- Decreasing consumption chooses the high-fill solution if cheaper.
local reverse={min=p(.1,2,.1),max=p(.9,1,1)}
local rm=op.prepare(reverse,0,'consumption');close(assert(op.solve(rm,90)).consumption,90)
-- Constant positive flow: maximize thrust at that flow, do not draw a fake range.
local flat={min=p(.1,1,.5),max=p(.8,1,1)}
local fm=op.prepare(flat,0,'consumption');close(assert(op.solve(fm,60)).thrust,6);assert(not op.solve(fm,30))
local gm=graph.model({{index=1,curve=flat}},'thrust',0,'consumption');assert(#gm.series[1].paths==0 and #gm.series[1].dots==1)
-- Equal thresholds, fully out-of-range breakpoints and a zero running minimum.
for _,x in ipairs({{min=p(2,1,1),max=p(3,2,.5)},{min=p(.5,1,1),max=p(.5,1,1)},{min=p(0,0,1),max=p(.8,2,.5)}}) do
 for _,mode in ipairs({'consumption','thrust'}) do
  local model=op.prepare(x,0,mode);local v=c.evaluate(x,.5,0);local a=assert(op.solve(model,v[mode]));close(a[mode],v[mode])
 end
end
local configs={{}};for i,a in ipairs(perf.components) do configs[#configs+1]={a.key};for j=i+1,#perf.components do configs[#configs+1]=loadout.sorted_modules(a.key,perf.components[j].key) end end
local cases,inversions,graphs=0,0,0
for _,mods in ipairs(configs) do for _,prom in ipairs({false,true}) do
 local cc={min=perf.scaled_point(base.min,mods,prom,'min'),max=perf.scaled_point(base.max,mods,prom,'max')}
 for _,level in ipairs({0,1,2,3,5}) do
  for _,mode in ipairs({'consumption','thrust'}) do
   local model=assert(op.prepare(cc,level,mode));assert(not op.solve(model,model.maximum+1))
   for i=0,100 do
    local original=assert(c.evaluate(cc,i/100,level));local solved=assert(op.solve(model,original[mode]),mode..' '..i..' '..original[mode])
    close(solved[mode],original[mode]);local check=c.evaluate(cc,solved.fill,level);close(check[mode],original[mode]);assert(solved.fill>=0 and solved.fill<=1)
    if mode=='thrust' then assert(solved.consumption<=original.consumption+1e-7) else assert(solved.thrust>=original.thrust-1e-7) end
    inversions=inversions+1
   end
   for _,metric in ipairs(graph.metric_buttons) do if metric~=mode then
    local gm=graph.model({{index=1,curve=cc,constraint=model}},metric,level,mode);assert(gm.xcap>=model.maximum and gm.count==1 and gm.cap>0)
    for _,path in ipairs(gm.series[1].paths) do
     for i,v in ipairs(path) do
      assert(v.fill>=0 and v.fill<=1 and v.value>=0 and v.value<=gm.cap+1e-7)
      if i>1 and i<#path then
       local solved=assert(op.solve(model,v.fill*gm.xcap));close(solved[metric]*((metric=='fill' or metric=='efficiency') and 100 or 1),v.value)
      end
     end
    end
    graphs=graphs+1
   end end
   cases=cases+1
  end
 end
end end
print('PASS: '..cases..' inverse design/quality/mode combinations, '..inversions..' inverse points, '..graphs..' constraint graphs; impossible targets, dual roots, flat/decreasing flow, discontinuities')
