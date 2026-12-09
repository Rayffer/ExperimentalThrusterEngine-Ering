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
 data.raw.item[c.item]={}; data.raw.recipe[c.item]={}
end
data.raw.item['ete-promethium-resonance-core']={};data.raw.recipe['ete-promethium-resonance-core']={}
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
  assert(data.raw.item[name].localised_description[2][1]==key)
  assert(data.raw.item[name].hidden==false and data.raw.item[name].place_result==name)
  local recipe=data.raw.recipe[name]; assert(recipe.enabled==false and recipe.hide_from_player_crafting==false and recipe.auto_recycle==false and recipe.unlock_results==true and recipe.categories[1]=="ete-design-reference" and #recipe.categories==1)
  assert(e.placeable_by[1].item==name and e.placeable_by[2].item=='thruster')
  count=count+1
 end
end
assert(count==21,count);print('PASS: all 21 generated entities and corresponding items use distinct valid flavor keys')

-- Simulate another mod changing vanilla in data-updates after ETE generated its variants.
local original={};for name,e in pairs(data.raw.thruster) do if name~='thruster' then original[name]={min=copy(e.min_performance),max=copy(e.max_performance)} end end
local vanilla=data.raw.thruster.thruster
for _,k in ipairs({'min_performance','max_performance'}) do vanilla[k].effectivity=vanilla[k].effectivity*5;vanilla[k].fluid_usage=vanilla[k].fluid_usage*2;vanilla[k].fluid_volume=vanilla[k].fluid_volume*3 end
vanilla.fuel_fluid_box={volume=500};vanilla.oxidizer_fluid_box={volume=400}
assert(data.raw['recipe-category']['ete-design-reference'])
data.raw.character={character={crafting_categories={'crafting','ete-design-reference'}}}
data.raw['assembling-machine']={all_crafter={crafting_categories={'advanced-crafting','ete-design-reference'}}}
require('data-final-fixes')
assert(#data.raw.character.character.crafting_categories==1)
assert(#data.raw['assembling-machine'].all_crafter.crafting_categories==1)
local function eq(a,b) assert(math.abs(a-b)<1e-10,tostring(a)..' != '..tostring(b)) end
for name,e in pairs(data.raw.thruster) do if name~='thruster' then
 for _,k in ipairs({'min','max'}) do local p=e[k..'_performance'];local old=original[name][k];eq(p.effectivity,old.effectivity*5);eq(p.fluid_usage,old.fluid_usage*2);eq(p.fluid_volume,old.fluid_volume*3) end
 assert(e.fuel_fluid_box.volume==500 and e.oxidizer_fluid_box.volume==400 and e.fuel_fluid_box~=vanilla.fuel_fluid_box)
end end
print('PASS: 21 variants inherit 5x effectiveness, 2x usage, 3x fluid volume and changed fluid boxes; relative multipliers unchanged')
