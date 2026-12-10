-- Mock LuaGuiElement with named children and invalidation on destroy.
local function element(args,parent)
 local e={valid=true,visible=true,children={},style={},tags={},parent=parent}
 for k,v in pairs(args or {}) do if k~="style" then e[k]=v end end
 e.add=function(a)
   local c=element(a,e);e.children[#e.children+1]=c;if c.name then assert(not e[c.name]);e[c.name]=c end;return c
 end
 e.destroy=function()
   e.valid=false
   if parent and e.name then parent[e.name]=nil end
 end
 return e
end
local sim=require('scripts.performance-simulator')
local research=require('shared.research');local loadout=require('shared.loadout');local discovery=require('shared.discovery')
local curve=require('shared.performance-curve')
prototypes={entity={},item={},quality={normal={level=0,localised_name='Normal'},legendary={level=5,localised_name='Legendary'},rare={level=2,localised_name='Rare'},secret={level=3,localised_name='Secret',hidden=true}}}
local function add(mods,prom)
 local n=loadout.variant_name(mods,prom);local p={type='thruster',name=n,localised_name=n,min_performance={fluid_volume=.1,fluid_usage=.1,effectivity=1},max_performance={fluid_volume=.8,fluid_usage=2,effectivity=.51}};prototypes.entity[n]=p;prototypes.item[n]={place_result=p};return n
end
local base=add({},false);local first=add({loadout.components[1]},false);local second=add({loadout.components[2]},false);local core=add({},true)
local function force(id)
 local f={index=id,technologies={}};for _,n in ipairs(research.technologies) do f.technologies[n]={researched=true} end
 f.is_quality_unlocked=function(q) return q=='normal' or q=='legendary' or q=='secret' end;return f
end
local a,b=force(1),force(2);local db={};discovery.record(db,1,first,loadout.get_loadout{name=first});discovery.record(db,2,second,loadout.get_loadout{name=second});discovery.record(db,1,core,loadout.get_loadout{name=core})
local function has(list,v) for _,n in ipairs(list) do if n==v then return true end end return false end
local designs,qs=sim.choices(a,db,prototypes.entity,prototypes.quality);assert(#designs==3 and has(designs,first) and has(designs,core) and not has(designs,second));assert(#qs==2 and qs[1]=='normal' and qs[2]=='legendary')
local other=sim.choices(b,db,prototypes.entity,prototypes.quality);assert(#other==2 and not has(other,first))
local frame=element{};local draft=frame.add{name='ete-bench-content',tags={draft='preserved'}}
local function open(n,q) assert(sim.open(frame,a,db,prototypes.entity,prototypes.quality,n,q));return frame[sim.name] end
local p=open(second,'rare');assert(not draft.visible and sim.is_open(frame));assert(p.tags.designs[p.tags.design_index]=='thruster');assert(p.tags.qualities[p.tags.quality_index]=='normal')
local stats=p['ete-sim-metrics'];local expected=curve.evaluate(assert(curve.read_curve(prototypes.entity[base])),.5,0);assert(stats['ete-sim-thrust'].caption[2]==string.format('%.3f',expected.thrust));assert(stats['ete-sim-consumption'].caption[2]==string.format('%.2f',expected.consumption))
local function button(p,kind,i) return p['ete-sim-'..kind..'-buttons']['ete-sim-'..kind..'-button-'..i] end
local function click(p,kind,i) return sim.click(frame,button(p,kind,i),a,db,prototypes.entity,prototypes.quality) end
local function highlight(p)
 for i,n in ipairs(p.tags.designs) do local e=button(p,'design',i);assert(e.toggled==(i==p.tags.design_index));assert(e.sprite=='item/'..n and e.quality==p.tags.qualities[p.tags.quality_index]);assert(e.tooltip==prototypes.entity[n].localised_name) end
 for i,q in ipairs(p.tags.qualities) do local e=button(p,'quality',i);assert(e.toggled==(i==p.tags.quality_index));assert(e.sprite=='quality/'..q) end
end
assert(not p['ete-sim-design'] and not p['ete-sim-quality']);assert(p['ete-sim-design-buttons'].column_count==8);highlight(p)
local core_index;for i,n in ipairs(p.tags.designs) do if n==core then core_index=i end end
assert(not sim.click(frame,{name='ete-sim-design-button-'..core_index,valid=true},a,db,prototypes.entity,prototypes.quality));assert(p.tags.designs[p.tags.design_index]==base)
assert(click(p,'design',core_index));assert(click(p,'quality',2));highlight(p)
assert(click(p,'quality',2));highlight(p)
local function preview(p) return p['ete-sim-body']['ete-sim-preview']['ete-sim-preview-sprite'] end
assert(p['ete-sim-body']['ete-sim-preview']['ete-sim-preview-icon']==nil);assert(preview(p).sprite=='ete-sim-preview-empty-empty-on');assert(p['ete-sim-body']['ete-sim-details']['ete-sim-icon'].quality=='legendary');assert(stats['ete-sim-thrust'].caption[2]==string.format('%.3f',expected.thrust*2.5))
assert(not sim.preview(a,db,prototypes.entity,prototypes.quality,second,'normal'));assert(not sim.preview(a,db,prototypes.entity,prototypes.quality,base,'rare'));assert(not sim.preview(a,db,prototypes.entity,prototypes.quality,base,'secret'))
a.technologies[research.core_technology].researched=false;assert(not sim.check_access(frame,a,db,prototypes.entity,prototypes.quality));assert(draft.visible and draft.tags.draft=='preserved' and not sim.is_open(frame));assert(not sim.preview(a,db,prototypes.entity,prototypes.quality,core,'normal'))
p=open(first,'legendary');assert(p.tags.designs[p.tags.design_index]==first);assert(not has(p.tags.designs,core));local saved=prototypes.entity[first].max_performance;prototypes.entity[first].max_performance=nil;assert(sim.refresh(frame,a,db,prototypes.entity,prototypes.quality));assert(p['ete-sim-metrics']['ete-sim-thrust'].caption[1]=='ete.sim-unavailable');assert(p['ete-sim-metrics']['ete-sim-consumption'].caption=='');prototypes.entity[first].max_performance=saved
sim.close(frame);assert(draft.visible and draft.tags.draft=='preserved');assert(db[1][first] and db[1][core] and not db[1][second]);assert(not sim.is_open(frame))
-- Open legacy drop-down panel from a prior save: close safely, preserve draft.
local legacy=frame.add{name=sim.name,tags={designs={base},qualities={'normal'}}};draft.visible=false
legacy.add{name='ete-sim-design',selected_index=1};legacy.add{name='ete-sim-quality',selected_index=1}
assert(not sim.check_access(frame,a,db,prototypes.entity,prototypes.quality));assert(draft.visible and not sim.is_open(frame))
-- Old button layout (atlas) and prior broken preview layout retained in saves.
for _,kind in ipairs({'atlas','unnamed-preview','missing-icon'}) do
  p=open(first,'legendary'); local body=p['ete-sim-body']; local box=body['ete-sim-preview']
  if kind=='atlas' then box.destroy();body.add{type='sprite',name='ete-sim-diagram'}
  elseif kind=='unnamed-preview' then preview(p).destroy();box.add{type='flow'}.add{type='flow'}.add{type='sprite-button',name='ete-sim-preview-icon'}
  else preview(p).destroy() end
  assert(not sim.refresh(frame,a,db,prototypes.entity,prototypes.quality));assert(draft.visible and draft.tags.draft=='preserved' and not sim.is_open(frame))
end
-- Confirm event safety through the actual control.lua handlers, not just renderer.
local handlers={};script={on_event=function(e,f) assert(not handlers[e]);handlers[e]=f end,on_init=function() end,on_configuration_changed=function() end,on_nth_tick=function() end};defines={events=setmetatable({},{__index=function(_,k)return k end}),print_sound={never=0}};settings={global={}};log=function()end
storage={ete_discovered=db,ete_open_entities={},ete_confirm_ticks={}};local screen={['ete-thruster-engineering']=frame};local player={index=1,force=a,gui={screen=screen},opened=frame};game={get_player=function()return player end};assert(loadfile('control.lua'))()
-- Click the real bench button with an unsaved draft, not an installed design.
local slot=draft.add{name='ete-slot-one',tags={item=loadout.component_items[loadout.components[1]]}}
draft.add{name='ete-slot-two',tags={}};draft.add{name='ete-promethium-slot',tags={}}
player.surface={index=1};storage.ete_open_entities[1]={valid=true,type='thruster',name='thruster',surface=player.surface,unit_number=8,quality={name='normal'}}
handlers.on_gui_click{player_index=1,element={name='ete-sim-open',valid=true}}
p=frame[sim.name];assert(p and p.tags.designs[p.tags.design_index]==first);assert(not draft.visible and slot.tags.item==loadout.component_items[loadout.components[1]])
handlers['ete-confirm-gui']{player_index=1,tick=5};assert(storage.ete_confirm_ticks[1]==nil);handlers.on_gui_click{player_index=1,element={name='ete-apply',valid=true}};assert(sim.is_open(frame));handlers.on_gui_click{player_index=1,element=button(p,'quality',2)};assert(p.tags.quality_index==2);highlight(p);assert(preview(p).sprite=='ete-sim-preview-'..loadout.components[1]:match('^[^-]+')..'-empty-off');handlers.on_gui_click{player_index=1,element=button(p,'design',1)};assert(p.tags.design_index==1 and p.tags.quality_index==2);highlight(p);assert(preview(p).sprite=='ete-sim-preview-empty-empty-off');handlers.on_gui_click{player_index=1,element={name='ete-sim-quality-button-1',valid=true}};assert(p.tags.quality_index==2 and sim.is_open(frame));
-- The close handler must not commit an existing confirm token while sim is open.
storage.ete_confirm_ticks[1]=5;handlers.on_gui_closed{player_index=1,element=frame,tick=5};assert(not frame.valid and not storage.ete_confirm_ticks[1]);
print('PASS: simulator force isolation, discovery/research and quality gates, rendering, real E02 estimates, invalid curves, retained drafts, button events, toggled states, stale buttons, legacy view and no Apply/Enter while simulating')
