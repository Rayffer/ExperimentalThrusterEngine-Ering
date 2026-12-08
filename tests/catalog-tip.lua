-- Run at mod root with a standalone Lua interpreter. Simulates data and GUI APIs.
local catalog=require('shared.catalog-gui')
local families,keys=catalog.families(function() return true end)
local entities={thruster={}}
for _,family in pairs(families) do
  if family.standard then entities[family.standard]={} end
  if family.resonant then entities[family.resonant]={} end
end
data={raw={thruster=entities}}
function data:extend(items)
  for _,item in ipairs(items) do
    self.raw[item.type]=self.raw[item.type] or {}; self.raw[item.type][item.name]=item
  end
end
require('prototypes.tips-and-tricks')
local tips=data.raw['tips-and-tricks-item']
local count=0; for _ in pairs(tips) do count=count+1 end; assert(count==7)
local tip=assert(tips['ete-engineering-guide-catalog'])
assert(tip.image==nil and tip.simulation and not tip.simulation.mods and not tip.simulation.update)
local source=tip.simulation.init
assert(source==catalog.simulation_init(function(name) return entities[name]~=nil end),'deterministic generation')
assert(not source:find('ete%-thruster%-') and not source:find('storage') and not source:find('require'), 'no spoilers or runtime dependencies')
local function widget(args)
  local w={children={}}
  for k,v in pairs(args) do w[k]=v end
  local values={}
  w.style=setmetatable({}, {__index=values,__newindex=function(_,k,v)
    if k=='vertical_spacing' then assert(w.type=='table' or (w.type=='flow' and w.direction=='vertical')) end
    if k=='horizontal_spacing' then assert(w.type=='table' or (w.type=='flow' and w.direction=='horizontal')) end
    values[k]=v
  end})
  w.add=function(a) local child=widget(a); w.children[#w.children+1]=child; return child end
  return w
end
local screen=widget({type='screen'})
local p={gui={screen=screen}}
local sim={create_test_player=function() return p end}
-- Execute actual generated script with only the simulation API in scope.
local chunk=assert(load(source,'catalog-tip','t',{game={simulation=sim}})); chunk()
local root=assert(screen.children[1]); assert(root.auto_center and root.name==catalog.name and sim.camera_player==p)
local slots,cards,counters,unknown,footers,quality=0,0,0,0,0,0
local function walk(w)
  assert(w.type~='scroll-pane')
  if w.name=='ete-catalog-icon' then
    slots=slots+1; assert(not w.enabled and not w.sprite and not next(w.tags))
    assert(w.tooltip[1]=='ete.catalog-undiscovered-hint')
  elseif w.type=='frame' and w.style.width==228 then cards=cards+1 end
  if type(w.caption)=='table' then
    if w.caption[1]=='ete.catalog-discovered-count' then counters=counters+1; assert(w.caption[2]==0 and w.caption[3]==21) end
    if w.caption[1]=='ete.catalog-unknown-family' then unknown=unknown+1 end
  end
  if w.name=='ete-catalog-refresh' or w.name=='ete-catalog-close' then assert(w.enabled==false); footers=footers+1 end
  if w.name=='ete-catalog-quality-button-normal' then assert(w.enabled==false and w.toggled); quality=quality+1 end
  for _,c in ipairs(w.children) do walk(c) end
end
walk(root)
assert(slots==21 and cards==12 and counters==1 and unknown==11 and footers==2 and quality==1)
print('PASS: native tip init compiled and executed; 21 anonymous slots, 12 panels, 0/21, centered, no scrolling, no runtime scripts')
