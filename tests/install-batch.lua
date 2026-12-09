-- Exercise real queued-install handlers and notification module with a fake runtime.
local callbacks,nth={},{}
script={on_event=function(id,fn) callbacks[id]=fn end,on_nth_tick=function(n,fn) nth[n]=fn end,on_init=function() end,on_configuration_changed=function(fn) callbacks.configuration_changed=fn end}
defines={events=setmetatable({},{__index=function(_,k) return k end}),inventory={hub_main=1},print_sound={never=0,use_player_settings=1},print_skip={never=0}}
settings={global={['ete-install-slice-budget']={value=1}}}
local queue=require('scripts.queue-view')
queue.mark=function() end; queue.clear_marker=function() end; queue.sync_markers=function() end; queue.refresh_all=function() end
local module='vulcanus-combustion-liner'
local part='ete-'..module
local core='ete-promethium-resonance-core'
local name='ete-thruster-'..module..'-promethium'
local tech={}; for _,t in ipairs(require('shared.research').technologies) do tech[t]={researched=true} end
local visible,visibility_calls={},0
local force={index=1,technologies=tech,recipes={[name]={enabled=false}},print=function() end,connected_players={},
  set_script_visible=function(id,value) visible[id.type..":"..id.name]=value; visibility_calls=visibility_calls+1 end}
local msgs={}
local players={}
local function new_player(id,mode,sound)
  local p={index=id,valid=true,connected=true,force=force,mod_settings={['ete-install-notifications']={value=mode},['ete-install-sound']={value=sound}}}
  msgs[id]={}; p.print=function(msg,opts) msgs[id][#msgs[id]+1]={msg=msg,opts=opts} end
  players[id]=p; force.connected_players[#force.connected_players+1]=p
  return p
end
new_player(1,'batch','completed'); new_player(2,'completed','none'); new_player(3,'none','all'); new_player(4,'individual','completed')
local function platform(id)
  local stock,stats={}, {inventory=0,counts=0,removes=0}
  local function key(s) return s.name..':'..(s.quality or 'normal') end
  local inv={valid=true,get_item_count=function(s) stats.counts=stats.counts+1; return stock[key(s)] or 0 end,
    remove=function(s) stats.removes=stats.removes+1; local k=key(s); local n=math.min(stock[k] or 0,s.count); stock[k]=(stock[k] or 0)-n; return n end,
    insert=function(s) local k=key(s); stock[k]=(stock[k] or 0)+s.count; return s.count end}
  local surface={index=id,name='surface'..id,platform={name='Ship '..id,hub={valid=true,get_inventory=function() stats.inventory=stats.inventory+1; return inv end}}}
  surface.can_fast_replace=function() error('unpaid configured thruster must not be swapped') end
  return surface,stock,stats,inv
end
local surface,stocks,stats,inv=platform(2)
local surface2,stocks2,stats2=platform(3)
prototypes={item={[name]={place_result={name=name}}},recipe={[name]={}},entity={thruster={localised_name='base'},[name]={type="thruster",localised_name={'ete.thruster-resonant-designation',{'ete.thruster-design-vulcanus-combustion-liner'}}}}}
game={forces={force},tick=0,connected_players=force.connected_players,get_player=function(id) return players[id] end}; log=function() end
storage={ete_loadouts={},ete_pending_builds={},ete_open_entities={},ete_discovered={}}
local registrations={}
script.register_on_object_destroyed=function(e)
  local r=registrations[e.unit_number] or (e.unit_number+100000); registrations[e.unit_number]=r; return r
end
require('control')
local function entity(id,q,s)
 return {name=name,type='thruster',valid=true,unit_number=id,surface=s or surface,force=force,position={x=id*4,y=6.5},quality={name=q},disabled_by_script=false,to_be_deconstructed=function() return false end}
end
local function build(e) callbacks.on_space_platform_built_entity{entity=e,stack={name='thruster'}} end
local function tick(n) game.tick=n; callbacks.on_tick{tick=n} end
local function queued() local n=0; for _ in pairs(storage.ete_pending_builds) do n=n+1 end; return n end
local function flatten(x)
 if type(x)~='table' then return tostring(x) end
 local out={}; for _,v in ipairs(x) do out[#out+1]=flatten(v) end; return table.concat(out,' ')
end
-- 500 engines with no stock, then supply all. Bounded checks and transactions.
local engines={}
for i=1,500 do engines[i]=entity(i,i<=400 and 'normal' or 'rare'); build(engines[i]) end
assert(queued()==500 and stats.removes==0 and stats.counts==0,'no work inside mass build events')
assert(visibility_calls==0 and not force.recipes[name].enabled,'unpaid builds never expose a design')
for t=1,600 do
 local prev=stats.counts; tick(t); assert(stats.counts-prev<=4,'stock queries bounded per slice'); assert(queued()==500)
end
stocks[part..':normal']=400; stocks[core..':normal']=400; stocks[part..':rare']=100; stocks[core..':rare']=100
local completion
for t=601,4000 do
 local before=queued(); local removes=stats.removes; tick(t)
 assert(before-queued()<=(t%5==0 and 1 or 0),'strict installation budget')
 assert(stats.removes-removes<=2,'strict transaction budget')
 if queued()==0 then completion=t; break end
end
assert(completion and stats.removes==1000 and not engines[500].disabled_by_script,'all 500 paid')
assert(visibility_calls==3 and visible['item:'..name] and visible['entity:'..name] and visible['recipe:'..name],'first paid installation exposes exactly one design, not 500 updates')
assert(force.recipes[name].enabled,'paid design unlocks reference recipe')
assert(stocks[part..':normal']==0 and stocks[core..':rare']==0,'quality respected')
assert(#msgs[2]==0,'do not complete while the queue may receive another blueprint wave')
for t=completion+1,completion+960 do tick(t) end
completion=completion+960
assert(#msgs[2]==1 and msgs[2][1].opts.sound==0,'completion only')
assert(#msgs[3]==0,'disabled receives nothing')
assert(#msgs[4]==501 and msgs[4][501].opts.sound==1,'individual plus completion')
local audible=0; for _,m in ipairs(msgs[1]) do if m.opts.sound==1 then audible=audible+1 end end
assert(audible==1 and #msgs[1]<20,'batch sound only once')
local text=flatten(msgs[2][1].msg)
assert(text:find('500',1,true) and text:find('[img=item/'..part..'] ×400',1,true),'actual quantities')
-- New configured engines supplied with stock still enter queue, even with live redo.
local redo=2; players[1].undo_redo_stack={get_redo_item_count=function() return redo end}
local a=entity(501,'normal'); a.last_user=players[1]; stocks[part..':normal']=1; stocks[core..':normal']=1; build(a)
assert(a.disabled_by_script and queued()==1,'stocked build deferred')
local function advance_until_empty(start)
 for t=start,start+1000 do tick(t); if queued()==0 then return t end end
 error('queue did not empty')
end
completion=advance_until_empty(completion+1)
assert(not a.disabled_by_script and redo==2,'configured motor paid in place without touching redo')
-- Legacy tagged vanilla requests must pause visibly and resume when redo empties.
local b=entity(502,'normal'); b.name='thruster'; b.last_user=players[1]
local replacement_count=0
surface.can_fast_replace=function() return true end
surface.create_entity=function(args)
 assert(args.name==name); replacement_count=replacement_count+1; b.valid=false
 local e=entity(1502,'normal'); e.last_user=players[1]; return e
end
stocks[part..':normal']=1; stocks[core..':normal']=1
callbacks.on_space_platform_built_entity{entity=b,stack={name='thruster'},tags={ete_modules={module},ete_promethium=true}}
assert(queued()==1 and replacement_count==0)
for t=completion+1,completion+150 do tick(t) end
assert(queued()==1 and replacement_count==0 and stocks[part..':normal']==1,'legacy redo guard protects materials')
redo=0; completion=advance_until_empty(completion+151)
assert(replacement_count==1 and stocks[part..':normal']==0,'legacy resumes after redo cleared')
-- Separate platform and rejected payment retry: failed attempts count towards budget.
local c=entity(503,'normal',surface2); build(c); stocks2[part..':normal']=1; stocks2[core..':normal']=1
local old_remove=surface2.platform.hub.get_inventory().remove; local iv=surface2.platform.hub.get_inventory(); local calls=0
iv.remove=function(s) calls=calls+1; if calls==2 then return 0 end; return old_remove(s) end
local first=completion+1; while first%5~=0 do first=first+1 end
for t=completion+1,first do tick(t) end
assert(c.disabled_by_script and stocks2[part..':normal']==1 and stocks2[core..':normal']==1,'rollback correct')
completion=advance_until_empty(first+1)
assert(not c.disabled_by_script and stocks2[part..':normal']==0,'retry works')
print('PASS: 500 pending motors, bounded checks and transactions, notification aggregation, quality, in-place redo, legacy redo resume, rollback and retry; completed at tick '..completion)

-- Destroy paid engines without mining: native destruction must remove state
-- without crediting a single component or removing discovered designs.
local function destroy(e)
  e.valid=false
  callbacks.on_object_destroyed{registration_number=registrations[e.unit_number]}
end
local discovered=storage.ete_discovered[force.index]
assert(discovered and next(discovered))
for _,e in ipairs(engines) do
  destroy(e)
  assert(not storage.ete_loadouts[e.unit_number] and not storage.ete_lifecycle_by_unit[e.unit_number])
end
assert(stocks[part..':normal']==0 and stocks[core..':rare']==0,'destruction never refunds components')
assert(storage.ete_discovered[force.index]==discovered,'discovery survives destruction')
-- 500 unpaid engines on a doomed platform; unrelated live order survives.
local doomed,doomed_stock=platform(4)
local pending={}
for i=1,500 do pending[i]=entity(2000+i,'normal',doomed); build(pending[i]) end
local survivor=entity(3000,'rare',surface2); build(survivor)
assert(queued()==501)
local marker_clears=0; queue.clear_marker=function() marker_clears=marker_clears+1 end
storage.ete_install_notices=storage.ete_install_notices or {}; storage.ete_install_notices[1]={['4:1']={surface=4},['3:1']={surface=3}}
callbacks.on_surface_deleted{surface_index=4}
assert(not storage.ete_install_notices[1]['4:1'] and storage.ete_install_notices[1]['3:1'])
for _,e in ipairs(pending) do destroy(e); assert(not storage.ete_pending_builds[e.unit_number]) end
assert(queued()==1 and storage.ete_pending_builds[3000] and marker_clears==500)
assert(not next(doomed_stock),'unpaid destruction never creates materials')
callbacks.on_object_destroyed{registration_number=9999999}
assert(queued()==1,'ignore unrelated registrations')
-- Configuration change: retain live paid provenance and pending identity,
-- prune old orphaned loadout and invalid pending request.
storage.ete_loadouts[99999]={component_quality='rare'}
storage.ete_loadouts[c.unit_number].component_quality='rare'
storage.ete_pending_builds[99998]={entity={valid=false}}
game.connected_players={}
surface.find_entities_filtered=function(q) return {} end
surface2.find_entities_filtered=function(q) if q.type=='thruster' then return {c,survivor} end return {} end
game.surfaces={surface,surface2}
visible={}
callbacks.configuration_changed()
assert(visible["item:"..name],"migration restores visibility from saved discovery")
assert(storage.ete_loadouts[c.unit_number].component_quality=='rare','preserve existing paid quality')
assert(not storage.ete_loadouts[99999] and not storage.ete_pending_builds[99998],'prune stale records')
assert(queued()==1 and storage.ete_pending_builds[3000].unpaid and survivor.disabled_by_script)
assert(storage.ete_lifecycle_by_unit[c.unit_number] and storage.ete_lifecycle_by_unit[3000])
assert(storage.ete_discovered[force.index]==discovered)
-- Permanent player removal only, not a regular disconnect.
storage.ete_clipboard[88]={}; storage.ete_confirm_ticks={[88]=1}; storage.ete_guide_notified_235={['88:1']=true,['8:1']=true}
callbacks.on_player_removed{player_index=88}
assert(not storage.ete_clipboard[88] and not storage.ete_confirm_ticks[88] and not storage.ete_guide_notified_235['88:1'] and storage.ete_guide_notified_235['8:1'])
print('PASS: 500 paid and 500 unpaid destroyed, isolated platforms, cleanup without refunds, configuration migration and player removal')
