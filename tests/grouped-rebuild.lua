-- Run from mod root with Lua 5.2+ or texlua. Executes actual control handlers
-- against deterministic mock engine and inventory objects, not Factorio itself.
local callbacks,nth={},{}
script={on_event=function(id,fn) callbacks[id]=fn end,on_nth_tick=function(n,fn) nth[n]=fn end,
  on_init=function() end,on_configuration_changed=function() end}
defines={events=setmetatable({},{__index=function(_,k) return k end}),inventory={hub_main=1},print_sound={never=0,use_player_settings=1}}
local history=require('scripts.construction-history')
local queue=require('scripts.queue-view')
queue.mark=function() end; queue.clear_marker=function() end; queue.sync_markers=function() end; queue.refresh_all=function() end
local parts={'vulcanus-combustion-liner','fulgora-induction-coil','gleba-bioadaptive-lattice','aquilo-cryogenic-regulator'}
local core='ete-promethium-resonance-core'
local tech={}; for _,t in ipairs(require('shared.research').technologies) do tech[t]={researched=true} end
local visible={}
local force={index=1,technologies=tech,recipes={},print=function() end,set_script_visible=function(id,value) visible[id.type..":"..id.name]=value end}
local stocks={}; local function key(s) return s.name..':'..(s.quality or 'normal') end
local inv={valid=true,get_item_count=function(s) return stocks[key(s)] or 0 end,
  remove=function(s) local k=key(s); local n=math.min(stocks[k] or 0,s.count); stocks[k]=(stocks[k] or 0)-n; return n end,
  insert=function(s) local k=key(s); stocks[k]=(stocks[k] or 0)+s.count; return s.count end}
local surface={index=2,name='test platform',platform={name='test platform',hub={valid=true,get_inventory=function() return inv end}}}
local swaps=0; surface.can_fast_replace=function() swaps=swaps+1; return false end
prototypes={entity={thruster={localised_name='base'}},item={},recipe={}}; game={tick=1,connected_players={},get_player=function() end}; log=function() end
storage={ete_loadouts={},ete_pending_builds={},ete_open_entities={},ete_discovered={}}
local registrations={}
script.register_on_object_destroyed=function(e)
  local r=registrations[e.unit_number] or (e.unit_number+100000); registrations[e.unit_number]=r; return r
end
require('control')
local function check(x,msg) assert(x,msg) end
local function entity(id,mods,prom,q)
  local sorted={}; for _,m in ipairs(mods) do sorted[#sorted+1]=m end; table.sort(sorted)
  local name='ete-thruster'; for _,m in ipairs(sorted) do name=name..'-'..m end; if prom then name=name..'-promethium' end
  prototypes.entity[name]={type="thruster",localised_name=name}
  prototypes.item[name]={place_result={name=name}}
  prototypes.recipe[name]={}; force.recipes[name]={enabled=false}
  local e={name=name,type='thruster',valid=true,unit_number=id,surface=surface,force=force,position={x=id*4,y=6.5},quality={name=q},disabled_by_script=false,to_be_deconstructed=function() return false end}
  return e
end
local build=callbacks.on_space_platform_built_entity
local mine=callbacks.on_space_platform_mined_entity
local function buffer_for(e)
  local result={name=e.name,valid_for_read=true,count=1,quality=e.quality,health=1}; local returned={}
  result.set_stack=function(s) result.name=s.name; return true end
  local b={valid=true,[1]=result,insert=function(s) returned[s.name]=(returned[s.name] or 0)+s.count; return s.count end,
    remove=function() error('unexpected rollback') end}
  return b,result,returned
end
-- All 11 R3 variants, same build tick, no components. Never replace them,
-- never discover or refund a part until the full transaction succeeds.
local engines={entity(1,{},true,'normal')}; for i,m in ipairs(parts) do
  engines[#engines+1]=entity(#engines+1,{m},true,'normal')
  for j=i+1,#parts do engines[#engines+1]=entity(#engines+1,{m,parts[j]},true,'normal') end
end
for _,e in ipairs(engines) do build{entity=e,stack={name='thruster'}} end
for _,e in ipairs(engines) do check(e.disabled_by_script and storage.ete_pending_builds[e.unit_number].unpaid,'unpaid motor retained and disabled') end
check(swaps==0 and not next(storage.ete_discovered) and not next(visible),'no native swap, visibility or discovery before payment')
-- A repeated build event must not discard the unpaid state.
build{entity=engines[2],stack={name='thruster'}}; check(storage.ete_pending_builds[engines[2].unit_number].unpaid,'duplicate event keeps unpaid status')
-- Undo before payment: only the base motor is returned.
local b,item,returned=buffer_for(engines[1]); mine{entity=engines[1],buffer=b}; engines[1].valid=false
check(item.name=='thruster' and not next(returned),'unpaid undo refunds base only')
-- Redo creates new unit, but retains that new identity throughout payment.
engines[1]=entity(99,{},true,'normal'); build{entity=engines[1],stack={name='thruster'}}
stocks[core..':normal']=11; for _,m in ipairs(parts) do stocks['ete-'..m..':normal']=4 end
for t=1,55 do game.tick=t; callbacks.on_tick{tick=t} end
check(not next(storage.ete_pending_builds),'all 11 paid across 55 ticks')
check(swaps==0 and stocks[core..':normal']==0,'no replacement and all cores paid')
for _,m in ipairs(parts) do check(stocks['ete-'..m..':normal']==0,'all planetary parts paid exactly once') end
for _,e in ipairs(engines) do
  check(e.valid and not e.disabled_by_script and storage.ete_loadouts[e.unit_number],'same entity enabled on payment')
  check(visible['item:'..e.name] and visible['entity:'..e.name] and visible['recipe:'..e.name],'R3 exposed after payment')
  local b,item,returned=buffer_for(e); mine{entity=e,buffer=b}; e.valid=false
  check(item.name=='thruster' and returned[core]==1,'paid undo returns one core and base')
  for _,m in ipairs(parts) do check((returned['ete-'..m] or 0)==(e.name:find(m,1,true) and 1 or 0),'paid undo returns exact planetary parts') end
end
-- Quality shortage must not consume normal items for a rare motor.
local rare=entity(200,{parts[1]},true,'rare'); stocks[core..':normal']=3; stocks['ete-'..parts[1]..':normal']=3
build{entity=rare,stack={name='thruster'}}; for t=56,65 do game.tick=t; callbacks.on_tick{tick=t} end
check(rare.disabled_by_script and stocks[core..':normal']==3,'quality mismatch stays unpaid')
-- Redo stack guard for automatic pending conversions.
local player={valid=true,undo_redo_stack={get_redo_item_count=function() return 2 end}}
check(history.redo_pending(player) and not history.redo_pending(nil),'redo guard')
print('PASS: grouped rebuild (11 variants), identity, duplicate events, refund, quality, redo guard')
-- Real catalog handler, mock widget tree: check all 21 cells exist from zero,
-- position/size remains fixed after discovery and locked entries are not usable.
local function widget(args,parent)
  local style_values={}
  local style=setmetatable({}, {
    __index=style_values,
    __newindex=function(_,k,v)
      if k=='vertical_spacing' then
        assert(args.type=='table' or args.type=='tabbed-pane' or (args.type=='flow' and args.direction~='horizontal'), 'vertical_spacing incompatible with '..args.type)
      elseif k=='horizontal_spacing' then
        assert(args.type=='table' or (args.type=='flow' and args.direction~='vertical'), 'horizontal_spacing incompatible with '..args.type)
      end
      style_values[k]=v
    end
  })
  local w={valid=true,style=style,children={},tags=args.tags or {},name=args.name,type=args.type,caption=args.caption,sprite=args.sprite}
  w.add=function(a) return widget(a,w) end
  w.destroy=function() w.valid=false; if parent and w.name then parent[w.name]=nil end end
  if parent then parent.children[#parent.children+1]=w; if w.name then parent[w.name]=w end end
  return w
end
-- Verify the stricter mock reproduces the reported native FrameStyle failure.
check(not pcall(function() widget({type='frame'}).style.vertical_spacing=1 end),'reject spacing on frame')
for _,e in ipairs(engines) do
  local name=e.name:gsub('%-promethium$',''); if name~='ete-thruster' then prototypes.entity[name]={type="thruster",localised_name=name}
  prototypes.item[name]={place_result={name=name}}
  prototypes.recipe[name]={}; force.recipes[name]={enabled=false} end
end
prototypes.quality={normal={level=0,localised_name='Normal'}}
force.is_quality_unlocked=function(q) return q=='normal' end
player.force=force; player.index=1; player.gui={screen=widget({type='screen'})}; player.print=function() end
game.get_player=function() return player end
storage.ete_discovered={}
local function open_and_scan()
  callbacks['ete-open-catalog']{player_index=1}
  local frame=player.gui.screen['ete-design-catalog']; local slots={}; local panels={}; local counter
  local function walk(w,path)
    check(w.type~='scroll-pane','catalog contains no scroll pane')
    if w.name=='ete-catalog-icon' then slots[#slots+1]={path=path,enabled=w.enabled==true,design=w.tags.design} end
    if w.type=='frame' and w.style.width==228 then panels[#panels+1]=path..':'..tostring(w.style.minimal_height); check(w.style.height==nil and w.style.maximal_height==nil,'card height grows naturally') end
    if type(w.caption)=='table' and w.caption[1]=='ete.catalog-discovered-count' then counter=w.caption end
    for i,c in ipairs(w.children) do walk(c,path..'/'..i) end
  end
  walk(frame,'catalog'); return slots,panels,counter
end
local slots,panels,counter=open_and_scan()
check(#slots==21 and #panels==12 and counter[2]==0 and counter[3]==21,'fixed full catalog at zero discoveries')
for _,slot in ipairs(slots) do check(not slot.enabled and slot.design==nil,'unknown slots disabled and anonymous') end
storage.ete_discovered[1]={[engines[1].name]={modules={},promethium=true}}
local next_slots,next_panels,next_counter=open_and_scan()
check(#next_slots==21 and table.concat(panels)==table.concat(next_panels) and next_counter[2]==1,'fixed layout after discovery')
local enabled=0
for i,slot in ipairs(next_slots) do check(slot.path==slots[i].path,'stable slot position'); if slot.enabled then enabled=enabled+1 end end
check(enabled==1,'one discovered selectable slot')
print('PASS: catalog zero/one discoveries, 21 slots, 12 stable panels, progress and click gating')

-- All discovered slots should still open with the stricter GUI mock.
for _,e in ipairs(engines) do
  local modules={}
  for _,m in ipairs(parts) do if e.name:find(m,1,true) then modules[#modules+1]=m end end
  storage.ete_discovered[1][e.name]={modules=modules,promethium=true}
  if #modules>0 then storage.ete_discovered[1][e.name:gsub('%-promethium$','')]={modules=modules,promethium=false} end
end
local full,full_panels,full_counter=open_and_scan()
check(#full==21 and full_counter[2]==21 and full_counter[3]==21,'all discovered')
for i,slot in ipairs(full) do check(slot.enabled and slot.path==slots[i].path,'all discovered selectable in fixed positions') end
print('PASS: strict spacing types and full catalog')

-- Opening a bench on one platform and moving to another must discard the draft.
for _,event_name in ipairs({'on_player_changed_surface','on_player_controller_changed'}) do
 local screen=player.gui.screen
 local bench=screen.add{type='frame',name='ete-thruster-engineering'}
 local picker=screen.add{type='frame',name='ete-component-picker'}
 storage.ete_open_entities[1]=rare
 storage.ete_confirm_ticks={[1]=123}
 callbacks[event_name]{player_index=1,tick=123}
 assert(not bench.valid and not picker.valid and not storage.ete_open_entities[1] and not storage.ete_confirm_ticks[1],'discard bench draft and pending confirm')
end
print('PASS: surface/controller changes close the engineering bench and picker without applying')
