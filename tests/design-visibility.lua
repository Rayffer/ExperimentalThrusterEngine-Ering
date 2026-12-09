-- Exercise actual visibility helper and runtime lifecycle callbacks, with the
-- documented UnlockableID schema. No native UI is simulated by these tests.
local ids=require('shared.loadout')
local discovery=require('shared.discovery')
local research=require('shared.research')
local visibility=require('scripts.design-visibility')
local names={}
prototypes={entity={},item={},recipe={}}
local function prototype(modules,prom)
  local name=ids.variant_name(modules,prom)
  names[#names+1]=name
  prototypes.entity[name]={name=name,type='thruster'}
  prototypes.item[name]={place_result={name=name}}
  prototypes.recipe[name]={name=name,enabled=false}
  return name
end
local core=prototype({},true)
for i,a in ipairs(ids.components) do
  prototype({a},false); prototype({a},true)
  for j=i+1,#ids.components do
    local modules=ids.sorted_modules(a,ids.components[j])
    prototype(modules,false); prototype(modules,true)
  end
end
assert(#names==21)
prototypes.entity.thruster={type='thruster'}
prototypes.item.thruster={place_result={name='thruster'}}
prototypes.entity['ete-thruster-foreign']={type='thruster'}
prototypes.item['ete-thruster-foreign']={place_result={name='ete-thruster-foreign'}}
local function new_force(index)
  local f={index=index,technologies={},recipes={},connected_players={},visible={},calls=0}
  for _,t in ipairs(research.technologies) do f.technologies[t]={name=t,researched=true,force=f} end
  for _, name in ipairs(names) do f.recipes[name]={enabled=false} end
  f.set_script_visible=function(id,value)
    assert(type(id)=='table' and (id.type=='item' or id.type=='entity' or id.type=='recipe'))
    assert(prototypes[id.type][id.name] and type(value)=='boolean')
    assert(id.name~='thruster' and id.name~='ete-thruster-foreign')
    f.visible[id.type..':'..id.name]=value; f.calls=f.calls+1
  end
  return f
end
local a,b=new_force(1),new_force(2)
local callbacks={}
script={on_event=function(id,fn) callbacks[id]=fn end,on_nth_tick=function() end,
  on_init=function(fn) callbacks.init=fn end,on_configuration_changed=function(fn) callbacks.change=fn end}
defines={events=setmetatable({},{__index=function(_,k) return k end})}
game={forces={a,b},surfaces={},connected_players={},get_player=function() end}
storage={}
log=function() end
local queue=require('scripts.queue-view');queue.sync_markers=function() end
require('control')
callbacks.init()
assert(a.calls==63 and b.calls==63,'21 designs x 3 prototypes per force')
local function check(f,name,expected)
  for _,kind in ipairs{'item','entity','recipe'} do assert(f.visible[kind..':'..name]==expected,kind..':'..name) end
  assert(f.recipes[name].enabled==expected,'force recipe follows paid discovery and research')
  assert(not prototypes.recipe[name].enabled,'reference recipe is disabled by default')
end
for _,n in ipairs(names) do check(a,n,false);check(b,n,false) end
local name=ids.variant_name({ids.components[1]},false)
local resonant=ids.variant_name({ids.components[1]},true)
discovery.record(storage.ete_discovered,a.index,name,ids.get_loadout({name=name}))
visibility.sync_design(a,storage.ete_discovered,name)
check(a,name,true);check(b,name,false);check(a,resonant,false)
-- Old discoveries, including those with no surviving entities, are restored.
a.visible={};b.visible={}
callbacks.change()
check(a,name,true);check(a,resonant,false);check(b,name,false)
local t=a.technologies[research.technologies[1]]
t.researched=false;callbacks.on_research_reversed{research=t}
check(a,name,false);assert(discovery.known(storage.ete_discovered,a.index,name))
t.researched=true;callbacks.on_research_finished{research=t};check(a,name,true)
a.visible={};a.recipes[name].enabled=false;callbacks.on_technology_effects_reset{force=a};check(a,name,true)
a.visible={};callbacks.on_force_reset{force=a};check(a,name,true)
local c=new_force(3);callbacks.on_force_created{force=c};for _,n in ipairs(names) do check(c,n,false) end
-- Merging discoveries does not leak to unrelated forces.
discovery.record(storage.ete_discovered,b.index,core,ids.get_loadout({name=core}))
callbacks.on_forces_merged{source_index=b.index,destination=a}
check(a,name,true);check(a,core,true);check(a,resonant,false);check(c,core,false)
assert(not storage.ete_discovered[b.index])
-- A missing variant (e.g. another mod removed one) is skipped without errors.
prototypes.entity[resonant]=nil
visibility.sync_force(a,storage.ete_discovered)
-- Native Q is preferred; fallback selects a ghost and preserves quality.
local player={valid=true,force=a,selected={valid=true,surface={platform=true},type='thruster',name=name,quality={name='legendary'}},cursor_ghost={name={name='thruster'}}}
game.get_player=function() return player end
callbacks.on_player_pipette{player_index=1,item={name='thruster'}}
assert(player.cursor_ghost.name==name and player.cursor_ghost.quality=='legendary')
-- Native already picked correct item: leave untouched.
local native={name={name=name},quality={name='rare'}};player.cursor_ghost=native
callbacks.on_player_pipette{player_index=1,item={name=name}}
assert(player.cursor_ghost==native)
-- Q on a foreign/undiscovered ghost never records or exposes a design.
player.force=c;player.selected.type='entity-ghost';player.selected.ghost_type='thruster';player.selected.ghost_name=name
local base={name={name='thruster'}};player.cursor_ghost=base
callbacks.on_player_pipette{player_index=1,item={name='thruster'}}
assert(player.cursor_ghost==base and not storage.ete_discovered[c.index])
-- No unrelated physical stack is discarded, and failure to clear is safe.
player.force=a;player.selected.type='thruster';player.cursor_stack={valid_for_read=true,name='thruster'}
local clears=0;player.clear_cursor=function() clears=clears+1;return false end
callbacks.on_player_pipette{player_index=1,item={name='thruster'}}
assert(clears==1 and player.cursor_ghost==base)
player.cursor_stack.name='iron-plate';callbacks.on_player_pipette{player_index=1,item={name='thruster'}}
assert(clears==1)
player.cursor_stack.name='thruster';player.clear_cursor=function() player.cursor_stack=nil;return true end
callbacks.on_player_pipette{player_index=1,item={name='thruster'}}
assert(player.cursor_ghost.name==name and player.cursor_ghost.quality=='legendary')
print('PASS: 21 force-local visibility states, migration, research reversal/reset, force creation/merge, missing prototypes, native/fallback Q and quality; private reference recipe unlocks')
