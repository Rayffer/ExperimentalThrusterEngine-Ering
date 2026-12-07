-- Canonical identities and tag rules, independent of the runtime API.
local ids=require('shared.loadout')
local catalog=require('shared.catalog-gui')
local keys={'vulcanus-combustion-liner','fulgora-induction-coil','gleba-bioadaptive-lattice','aquilo-cryogenic-regulator'}
local expected={thruster={modules={},promethium=false}}
local checks=0
local function check(value,label) assert(value,label);checks=checks+1 end
local function eq(a,b) return table.concat(a,'|')==table.concat(b,'|') end
local function add(modules)
  local sorted={};for i,k in ipairs(modules) do sorted[i]=k end;table.sort(sorted)
  for _,core in ipairs({false,true}) do
    local name='ete-thruster'
    for _,k in ipairs(sorted) do name=name..'-'..k end
    if core then name=name..'-promethium' end
    if #sorted>0 or core then expected[name]={modules=sorted,promethium=core} end
  end
end
add({})
for i,key in ipairs(keys) do
  check(ids.components[i]==key,'component order')
  check(ids.component_items[key]=='ete-'..key,'item ID')
  check(ids.component_key_from_item('ete-'..key)==key,'reverse item ID')
  add({key})
  for j=i+1,#keys do add({key,keys[j]}) end
end
check(ids.prom_item=='ete-promethium-resonance-core','core item ID')
check(ids.component_key_from_item('thruster')==nil,'external item rejected')
local function exists(name) return expected[name]~=nil end
local n=0
for name,v in pairs(expected) do
  n=n+1
  check(ids.variant_name(v.modules,v.promethium)==name,'name '..name)
  local read=ids.get_loadout({name=name})
  check(eq(read.modules,v.modules) and read.promethium==v.promethium,'decode '..name)
  local tag=ids.tagged_loadout({ete_modules=v.modules,ete_promethium=v.promethium},exists)
  if name=='thruster' then check(tag==nil,'vanilla untagged') else
    check(tag and eq(tag.modules,v.modules) and tag.promethium==v.promethium,'tags '..name)
  end
  local copy=ids.copy_modules(v.modules)
  check(copy~=v.modules and eq(copy,v.modules),'independent copy '..name)
end
check(n==22,'21 variants and vanilla')
local families,order=catalog.families(exists)
local seen={};local count=0
for _,k in ipairs(order) do
  local f=families[k]
  for _,kind in ipairs({'standard','resonant'}) do
    local name=f[kind]
    if name then
      check(expected[name] and not seen[name],'unique catalog name '..name)
      check(eq(f.modules,expected[name].modules),'catalog components '..name)
      seen[name]=true;count=count+1
    end
  end
end
check(#order==11 and count==21,'catalog coverage')
local a,b,c=keys[1],keys[2],keys[3]
check(eq(ids.sorted_modules(a,b),{b,a}),'alphabetical normalization')
check(eq(ids.sorted_modules(a,a),{a}),'duplicate selection')
check(eq(ids.sorted_modules('none',b),{b}),'empty selection')
local tags={ete_modules={a,'unrelated',a,b,c},ete_promethium=true}
local v=ids.tagged_loadout(tags,exists)
check(eq(v.modules,{b,a}) and v.promethium,'duplicate/unknown tags and two-slot cap')
check(#tags.ete_modules==5,'input tags unchanged')
check(ids.tagged_loadout(tags,function() return false end)==nil,'unavailable prototype')
check(ids.tagged_loadout({ete_modules='bad',ete_promethium='true'},exists)==nil,'invalid tag types')
check(ids.tagged_loadout(nil,exists)==nil,'missing tags')
check(ids.tagged_loadout({other=true},exists)==nil,'unrelated tags')
print('PASS: '..checks..' identity, catalog and blueprint-tag assertions')
