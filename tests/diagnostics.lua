local history=require('scripts.construction-history')
local messages,reads,queries=0,0,0
log=function() messages=messages+1 end
local surface={valid=true,index=2,platform={},find_entities_filtered=function() queries=queries+1;return {} end}
local position={x=0,y=0}
local e={valid=true,name='thruster',type='thruster',surface=surface,position=position,unit_number=1}
local action={type='built-entity',surface_index=2,target={name='thruster',position=position,quality='normal'}}
local stack={get_undo_item_count=function() reads=reads+1;return 1 end,get_redo_item_count=function() reads=reads+1;return 0 end,get_undo_item=function() reads=reads+1;return {action} end}
local player={valid=true,index=1,force={},surface=surface,undo_redo_stack=stack}
game={tick=1,surfaces={[2]=surface},get_player=function() return player end};storage={}
settings={global={['ete-verbose-diagnostics']={value=false}}}
local event={tick=1,player_index=1,actions={action}}
for i=1,1000 do history.placement(e,player,nil,'built');history.swap(surface,position,'thruster',1,e,player,'fast_replace');history.applied(event,'undo');history.trace('success') end
assert(messages==0 and reads==0 and queries==0 and not storage.ete_history_observations,'disabled diagnostics must perform no history reads or queries')
history.replace_failed('thruster','configured',1,'rejected');assert(messages==1,'warnings remain enabled')
settings.global['ete-verbose-diagnostics'].value=true
history.placement(e,player,nil,'built');history.applied(event,'undo');assert(reads>0 and queries==1 and #storage.ete_history_observations==1,'live enable')
history.after_tick({tick=2});assert(queries==2 and #storage.ete_history_observations==0,'next tick diagnostics')
history.applied(event,'redo');local oldreads,oldqueries,oldmessages=reads,queries,messages
settings.global['ete-verbose-diagnostics'].value=false
history.after_tick({tick=2});assert(not storage.ete_history_observations and reads==oldreads and queries==oldqueries and messages==oldmessages,'disable discards diagnostic observations')
settings=nil;assert(not history.verbose(),'missing setting safe in tests')
print('PASS: 1000 simulated diagnostic cycles disabled; warning retention, live enable/disable, observation cleanup')
