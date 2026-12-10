-- Run from extracted Core directory using Lua 5.2+ or tests/run_lua.py.
local handlers={}
script={on_event=function(event,fn) assert(not handlers[event],event); handlers[event]=fn end,
 on_init=function(fn) handlers.init=fn end,on_configuration_changed=function(fn) handlers.config=fn end,
 on_nth_tick=function() end,register_on_object_destroyed=function() return 1 end}
defines={events=setmetatable({},{__index=function(_,k) return k end}),print_sound={never=0}}
settings={global={}}
log=function() end
storage={}
local loadout=require('shared.loadout');local research=require('shared.research');local discovery=require('shared.discovery')
prototypes={entity={},item={},recipe={},quality={normal={name='normal'},legendary={name='legendary'}}}
local names={}
local function add(mods,prom)
 local name=loadout.variant_name(mods,prom);names[#names+1]=name
 prototypes.entity[name]={name=name,type='thruster',localised_name=name}
 prototypes.item[name]={name=name,place_result=prototypes.entity[name]};prototypes.recipe[name]={name=name}
 return name
end
local core=add({},true)
for i,a in ipairs(loadout.components) do add({a},false);add({a},true);for j=i+1,#loadout.components do local pair=loadout.sorted_modules(a,loadout.components[j]);add(pair,false);add(pair,true) end end
assert(#names==21)
local function force(i)
 local f={index=i,technologies={},recipes={},connected_players={},visible={},prints=0,writes=0}
 for _,t in ipairs(research.technologies) do f.technologies[t]={name=t,researched=false,force=f} end
 for _,n in ipairs(names) do f.recipes[n]={enabled=false} end
 f.set_script_visible=function(id,v) assert(type(v)=='boolean');f.visible[id.type..':'..id.name]=v;f.writes=f.writes+1 end
 f.is_quality_unlocked=function(q) return q=='normal' or q=='legendary' end
 f.print=function() f.prints=f.prints+1 end
 return f
end
local a,b=force(1),force(2)
local player
 game={forces={player=a,other=b},surfaces={},connected_players={},get_player=function()return player end}
assert(loadfile('control.lua'))()
local function assert_vis(f,name,v)
 assert(f.recipes[name].enabled==v,name..' recipe')
 for _,t in ipairs({'item','entity','recipe'}) do assert(f.visible[t..':'..name]==v,name..' '..t) end
end
handlers.init();assert(storage.ete_design_visibility_revision==1)
for _,f in ipairs({a,b}) do for _,n in ipairs(names) do assert_vis(f,n,false) end end
-- Exercise the actual discover closure used by the paid path and migration.
local function up(fn,name)
 for i=1,200 do local n,v=debug.getupvalue(fn,i);if not n then break end;if n==name then return v end end
 error('missing upvalue '..name)
end
local discover=up(handlers.init,'discover')
local function entity(f,n,unit) return {name=n,valid=true,type='thruster',force=f,unit_number=unit,surface={platform=true},quality={name='normal'}} end
local function unlock(f,mod)
 local t=f.technologies[research.component_technologies[mod]];t.researched=true;handlers.on_research_finished{research=t}
end
local single=loadout.variant_name({loadout.components[1]},false)
unlock(a,loadout.components[1]);assert_vis(a,single,false)
local e=entity(a,single,100);storage.ete_pending_builds[100]={unpaid=true};discover(e);assert_vis(a,single,false);assert(not discovery.known(storage.ete_discovered,1,single));storage.ete_pending_builds[100]=nil
 discover(e);assert_vis(a,single,true);assert_vis(b,single,false);assert(a.prints==1)
local writes=a.writes;discover(e);assert(a.prints==1 and a.writes==writes)
local t=a.technologies[research.component_technologies[loadout.components[1]]];t.researched=false;handlers.on_research_reversed{research=t};assert_vis(a,single,false);assert(discovery.known(storage.ete_discovered,1,single));unlock(a,loadout.components[1]);assert_vis(a,single,true)
-- Old save replaced by a same-version development ZIP, with a recorded design.
storage.ete_design_visibility_revision=nil;a.recipes[single].enabled=false;a.visible={};handlers.on_tick{tick=1};assert_vis(a,single,true);writes=a.writes;handlers.on_tick{tick=2};assert(a.writes==writes)
-- Reset/created/merged forces and configuration-change re-sync.
for _,ev in ipairs({'on_force_reset','on_technology_effects_reset'}) do a.recipes[single].enabled=false;handlers[ev]{force=a};assert_vis(a,single,true) end
local c=force(3);game.forces.third=c;handlers.on_force_created{force=c};for _,n in ipairs(names) do assert_vis(c,n,false) end
unlock(b,loadout.components[2]);local second=loadout.variant_name({loadout.components[2]},false);discover(entity(b,second,200));assert_vis(b,second,true);unlock(a,loadout.components[2]);handlers.on_forces_merged{source_index=2,destination=a};assert_vis(a,second,true);assert(not storage.ete_discovered[2])
handlers.config();assert_vis(a,single,true);assert_vis(a,second,true)
-- Catalog and Q both execute actual event handlers; mock LuaControl shape.
local screen={};local state={};local clears=0;local prints=0;local fail_clear=false
player=setmetatable({valid=true,index=1,force=a,gui={screen=screen},cursor_stack={valid_for_read=false},print=function()prints=prints+1 end}, {
 __index=function(_,k) if k=='cursor_ghost' then return state.ghost end end,
 __newindex=function(o,k,v) if k=='cursor_ghost' then state.ghost=v and {name=prototypes.item[v.name] or {name=v.name},quality=prototypes.quality[v.quality]} or nil else rawset(o,k,v) end end})
player.clear_cursor=function() clears=clears+1;if fail_clear then return false end;player.cursor_stack.valid_for_read=false;player.cursor_record=nil;state.ghost=nil;return true end
local function open(q) screen['ete-design-catalog']={valid=true,tags={quality=q},destroy=function()screen['ete-design-catalog']=nil end} end
local function click(n) handlers.on_gui_click{player_index=1,element={name='ete-catalog-icon',valid=true,tags={design=n}}} end
open('legendary');click(single);assert(not screen['ete-design-catalog']);assert(state.ghost.name.name==single and state.ghost.quality.name=='legendary');assert(not player.cursor_stack.valid_for_read)
-- Native Q base item, base ghost, unrelated item, and actual configured item.
player.selected=entity(a,single,100);player.selected.quality={name='legendary'};player.cursor_stack={valid_for_read=true,name='thruster'};handlers.on_player_pipette{player_index=1,item={name='thruster'}};assert(state.ghost.name.name==single and state.ghost.quality.name=='legendary' and clears==1)
player.cursor_ghost={name='thruster',quality='normal'};handlers.on_player_pipette{player_index=1,item={name='thruster'}};assert(state.ghost.name.name==single and state.ghost.quality.name=='legendary' and clears==1)
player.cursor_stack={valid_for_read=true,name='iron-plate'};handlers.on_player_pipette{player_index=1,item={name='thruster'}};assert(clears==1 and player.cursor_stack.name=='iron-plate')
open('normal');fail_clear=true;click(single);assert(screen['ete-design-catalog'] and prints==1 and player.cursor_stack.valid_for_read);fail_clear=false;click(single);assert(not screen['ete-design-catalog'] and state.ghost.name.name==single and state.ghost.quality.name=='normal')
open('normal');click(core);assert(screen['ete-design-catalog']);assert(state.ghost.name.name==single)
open('locked-quality');click(single);assert(screen['ete-design-catalog']);assert(state.ghost.quality.name=='normal')
-- A configured native ghost carries no explicit tags from the cursor. The
-- existing built handler derives them from its canonical prototype.
local ghost={valid=true,type='entity-ghost',ghost_type='thruster',ghost_name=single,surface={platform=true},force=a,tags={}}
handlers.on_built_entity{entity=ghost,player_index=1};assert(ghost.tags.ete_modules[1]==loadout.components[1] and ghost.tags.ete_promethium==false)
print('PASS: 21 designs, per-force discovery, unpaid protection, research, reset, merge, same-version migration, native catalog/Q, quality, cursor safety, ghost tags')
