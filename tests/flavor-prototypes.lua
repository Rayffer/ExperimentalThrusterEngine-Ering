local function copy(t)
  if type(t)~='table' then return t end
  local r={}; for k,v in pairs(t) do r[k]=copy(v) end; return r
end
table.deepcopy=copy
log=function() end
package.loaded['prototypes.thruster-appearance']={apply=function() end}
local base={fluid_volume=0.1,fluid_usage=0.5,effectivity=1}
data={raw={thruster={thruster={type="thruster",min_performance=copy(base),max_performance=copy(base)}},item={thruster={type="item"}},recipe={}}}
for _,c in ipairs(require('shared.performance').components) do
 data.raw.item[c.item]={}; data.raw.recipe['ete-craft-'..c.key]={}
end
data.raw.item['ete-promethium-resonance-core']={};data.raw.recipe['ete-synthesize-promethium-core']={}
function data:extend(items)
 for _,item in ipairs(items) do self.raw[item.type]=self.raw[item.type] or {};self.raw[item.type][item.name]=item end
end
require('prototypes.engineering')
local f=assert(io.open('locale/es-ES/ete.cfg'));local locale=f:read('*a'); f:close()
local keys={};local count=0
for name,e in pairs(data.raw.thruster) do
 if name~='thruster' then
  local desc=e.localised_description; local key=desc[2][1]; assert(key:match('^ete%.thruster%-flavor%-'))
  assert(locale:find(key:sub(5)..'=',1,true),key); assert(not keys[key],key); keys[key]=true
  assert(data.raw.item[name].localised_description[2][1]==key); count=count+1
 end
end
assert(count==21,count);print('PASS: all 21 generated entities and corresponding items use distinct valid flavor keys')
