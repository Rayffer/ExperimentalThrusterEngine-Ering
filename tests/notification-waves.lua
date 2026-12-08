local M=require("scripts.install-notifications")
local messages={}
defines={print_sound={never=0,use_player_settings=1},print_skip={never=0}}
local force={index=1,connected_players={}}
local player={index=1,valid=true,connected=true,force=force,mod_settings={['ete-install-notifications']={value='completed'},['ete-install-sound']={value='completed'}}}
player.print=function(msg,opts) messages[#messages+1]={msg=msg,opts=opts} end
force.connected_players={player}
local surface={index=2,platform={name='Ship'}}
local e={valid=true,surface=surface,force=force,name='ete-thruster-test',quality={name='normal'}}
prototypes={entity={}}; storage={};game={get_player=function()return player end}
local function valid(entity) return entity and entity.valid end
local function flush(t,p) M.flush(t,p or {},valid,true) end
-- 500 engines in five waves, with empty intervals of six seconds.
for wave=1,5 do
 local start=wave*360
 for j=1,100 do M.record(e,{},start) end
 flush(start)
 flush(start+300)
 assert(#messages==0,'premature completion or sound during staggered blueprint rebuild')
end
-- Queue can reappear while waiting; an unpaid paused request resets the quiet period.
flush(2300,{{entity=e}}); flush(2400); flush(3299)
assert(#messages==0,'pending request must postpone completion')
flush(3300)
assert(#messages==1 and messages[1].opts.sound==1,'one completion sound after quiet period')
local function text(x) if type(x)~='table' then return tostring(x) end local out={} for _,v in ipairs(x) do out[#out+1]=text(v) end return table.concat(out,' ') end
assert(text(messages[1].msg):find('500',1,true),'aggregate all 500 installations')
flush(3600);assert(#messages==1,'no repeated completion')
print('PASS: 500 staggered arrivals, paused request, 15-second quiet period, one sound')
