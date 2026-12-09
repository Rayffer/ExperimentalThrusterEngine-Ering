-- Check load ordering contract and run the actual compatibility pipeline.
-- Optional ETE_TFC_FIXTURE points at the external mod's data-final-fixes.lua.
local function copy(t)
  if type(t)~='table' then return t end
  local r={};for k,v in pairs(t) do r[k]=copy(v) end;return r
end
table.deepcopy=copy
log=function() end
package.loaded['prototypes.thruster-appearance']={apply=function() end}
local f=assert(io.open('info.json'));local info=f:read('*a');f:close()
assert(info:find('"? thruster-force-control >= 1.0.0"',1,true),'optional dependency must order TFC before ETE')
local fixture=os.getenv('ETE_TFC_FIXTURE')
local performance=require('shared.performance')
local function close(a,b) assert(math.abs(a-b)<1e-10,tostring(a)..' != '..tostring(b)) end
for multiplier=1,5 do
  local base={type='thruster', min_performance={fluid_volume=.1,fluid_usage=.5,effectivity=.8},max_performance={fluid_volume=.8,fluid_usage=1,effectivity=.6}}
  data={raw={thruster={thruster=copy(base)},item={thruster={type='item'}},recipe={}}}
  for _,c in ipairs(performance.components) do data.raw.item[c.item]={};data.raw.recipe[c.item]={} end
  data.raw.item['ete-promethium-resonance-core']={};data.raw.recipe['ete-promethium-resonance-core']={}
  function data:extend(items) for _,p in ipairs(items) do self.raw[p.type]=self.raw[p.type] or {};self.raw[p.type][p.name]=p end end
  dofile('prototypes/engineering.lua')
  local initial=copy(data.raw.thruster)
  settings={startup={['thruster-force-control-multiplier']={value=multiplier}}}
  if fixture then dofile(fixture) else
    -- Equivalent effect of TFC 1.0.0, applied only to vanilla in final-fixes.
    for _,k in ipairs{'min_performance','max_performance'} do local p=data.raw.thruster.thruster[k];p.effectivity=p.effectivity*multiplier end
  end
  dofile('data-final-fixes.lua')
  local n=0
  for name,e in pairs(data.raw.thruster) do
    for _,k in ipairs{'min_performance','max_performance'} do
      close(e[k].effectivity,initial[name][k].effectivity*multiplier)
      close(e[k].fluid_volume,initial[name][k].fluid_volume)
      close(e[k].fluid_usage,initial[name][k].fluid_usage)
    end
    if name~='thruster' then n=n+1 end
  end
  assert(n==21)
end
print('PASS: Thruster Force Control x1-x5; all 21 variants, both endpoints, no double scaling; '..(fixture and 'actual external script' or 'simulated external script'))
