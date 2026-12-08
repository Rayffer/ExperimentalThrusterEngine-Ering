-- Run from the mod root: lua tests/regression.lua (Lua 5.2+).
local p=require('shared.performance')
local d=require('shared.discovery')
local r=require('shared.research')
local total=0
local function check(condition,message) assert(condition,message); total=total+1 end
local function near(a,b) return math.abs(a-b)<1e-9 end
local families={{}}
for i,c in ipairs(p.components) do
  families[#families+1]={c.key}
  for j=i+1,#p.components do families[#families+1]={c.key,p.components[j].key} end
end
-- Frozen 0.5.19 baseline for 17 configurations plus the four explicitly
-- approved Chimera/Aurora variants in 0.6.9. Values are ordered as
-- min volume/usage/efficiency, max volume/usage/efficiency.
local locked_balance={
  ["vulcanus-combustion-liner:S"]={0.9,1.4,0.95,0.9,1.4,0.95},
  ["afterburner:S"]={0.918,1.47,1.1875,0.918,1.8375,1.1875},
  ["adaptive-combustion:S"]={1.008,1.575000,1.33,1.008,1.05,1.33},
  ["thermal-overdrive:S"]={0.765,1.26,1.33,0.765,1.26,1.5694},
  ["fulgora-induction-coil:S"]={1.02,1.05,1.25,1.02,1.05,1.25},
  ["bioelectromagnetic-cruise:S"]={1.1424,0.7875,2.3625,1.1424,0.7875,1.75},
  ["superconductive-acceleration:S"]={0.676260,0.945,1.75,0.676260,1.020600,1.75},
  ["gleba-bioadaptive-lattice:S"]={1.12,0.75,1.4,1.12,0.75,1.4},
  ["propellant-recovery:S"]={0.952,0.675,1.96,0.952,0.6075,2.254},
  ["aquilo-cryogenic-regulator:S"]={0.85,0.9,1.4,0.85,0.9,1.4},
  ["vulcanus-combustion-liner:R3"]={0.864,1.33,1.045,0.864,1.33,1.045},
  ["afterburner:R3"]={0.88128,1.3965,1.30625,0.88128,2.443875,1.30625},
  ["adaptive-combustion:R3"]={0.96768,2.49375000,1.463,0.96768,0.9975,1.463},
  ["thermal-overdrive:R3"]={0.7344,1.197,1.463,0.7344,1.197,2.25302},
  ["fulgora-induction-coil:R3"]={0.9792,0.9975,1.375,0.9792,0.9975,1.375},
  ["bioelectromagnetic-cruise:R3"]={1.096704,0.748125,3.94625,1.096704,0.748125,1.925},
  ["superconductive-acceleration:R3"]={0.28298880,0.89775,1.925,0.28298880,1.11321000,1.925},
  ["gleba-bioadaptive-lattice:R3"]={1.0752,0.7125,1.54,1.0752,0.7125,1.54},
  ["propellant-recovery:R3"]={0.91392,0.64125,2.156,0.91392,0.448875,3.1262},
  ["aquilo-cryogenic-regulator:R3"]={0.816,0.855,1.54,0.816,0.855,1.54},
  ["core:R3"]={0.96,0.95,1.1,0.96,0.95,1.1},
}
local balance_checked=0
local variants=0
local pairs_by_mode={}
for _,mods in ipairs(families) do
  for _,prom in ipairs({false,true}) do
    local lo=p.multipliers(mods,prom,'min'); local hi=p.multipliers(mods,prom,'max')
    if #mods>0 or prom then
      variants=variants+1
      local id=#mods==2 and p.synergy(mods).id or (#mods==1 and mods[1] or 'core')
      local key=id..':'..(prom and 'R3' or 'S')
      local expected=assert(locked_balance[key], 'untracked balance '..key)
      local actual={lo.volume,lo.usage,lo.efficiency,hi.volume,hi.usage,hi.efficiency}
      for i=1,6 do check(near(actual[i],expected[i]),'locked balance '..key..' stat '..i) end
      balance_checked=balance_checked+1
    end
    check(lo.volume>0 and hi.volume>0 and lo.usage>0 and hi.usage>0 and lo.efficiency>0 and hi.efficiency>0,'positive multipliers')
    check(.1*lo.volume<.8*hi.volume and .8*hi.volume<=1,'reachable ordered fill thresholds')
    check(.1*lo.usage<2*hi.usage,'ordered flow endpoints')
    check(1*lo.efficiency>=.51*hi.efficiency,'lower endpoint effectivity >= upper endpoint')
    if #mods==2 then
      local rev={mods[2],mods[1]}
      for _,endpoint in ipairs({'min','max'}) do
        local a,b=p.multipliers(mods,prom,endpoint),p.multipliers(rev,prom,endpoint)
        for k,v in pairs(a) do check(near(v,b[k]),'slot order independence') end
        local expected={volume=1,usage=1,efficiency=1}
        for _,k in ipairs(mods) do for stat in pairs(expected) do expected[stat]=expected[stat]*p.by_key[k][stat] end end
        if prom then for stat in pairs(expected) do expected[stat]=expected[stat]*p.core[stat] end end
        for _,effect in ipairs(p.synergy(mods).effects) do
          if effect.endpoint=='both' or effect.endpoint==endpoint then expected[effect.stat]=expected[effect.stat]*(1+effect.bonus*(prom and 3 or 1)) end
        end
        for k,v in pairs(a) do check(near(v,expected[k]),'signed resonance amplification') end
      end
      local mode=tostring(prom); pairs_by_mode[mode]=pairs_by_mode[mode] or {}
      table.insert(pairs_by_mode[mode],{id=p.synergy(mods).id,lo=lo,hi=hi})
    end
  end
end
check(variants==21,'21 non-vanilla variants')
check(balance_checked==21,'all 21 balance snapshots verified')
for mode,rows in pairs(pairs_by_mode) do
  local function best(metric,lower)
    local winner,value
    for _,row in ipairs(rows) do local x=metric(row); if not value or (lower and x<value) or (not lower and x>value) then winner,value=row.id,x end end
    return winner
  end
  check(best(function(x) return x.lo.usage*x.lo.efficiency end)=='adaptive-combustion','low-flow thrust role '..mode)
  check(best(function(x) return x.hi.usage*x.hi.efficiency end)=='afterburner','full-flow thrust role '..mode)
  check(best(function(x) return x.hi.usage end,true)=='propellant-recovery','low full-flow consumption role '..mode)
  check(best(function(x) return x.hi.volume end,true)=='superconductive-acceleration','fill response role '..mode)
  check(best(function(x) return x.hi.efficiency end)=='propellant-recovery','full-flow effectivity role '..mode)
  check(best(function(x) return x.lo.efficiency end)=='bioelectromagnetic-cruise','low-flow effectivity role '..mode)
end
local db={}; local design={modules={p.components[1].key,p.components[2].key},promethium=false}
check(not d.known(db,1,'a'),'initially unknown')
check(d.record(db,1,'a',design),'first discovery')
check(not d.record(db,1,'a',design),'idempotent discovery')
check(d.known(db,1,'a') and not d.known(db,2,'a'),'force isolation')
check(not d.known(db,1,'a-resonant'),'resonance separate')
check(d.record(db,2,'b',{modules=design.modules,promethium=true}),'second force discovery')
design.modules[1]='changed'; check(db[1].a.modules[1]~='changed','copied configuration')
d.merge(db,2,1); check(d.known(db,1,'a') and d.known(db,1,'b') and not db[2],'merge union')
local force={technologies={}}
check(not r.is_unlocked(force),'research locked initially')
force.technologies[r.technologies[1]]={researched=true}
check(r.is_unlocked(force),'independent unlock')
check(r.missing_technology(force,{p.components[1].key,p.components[2].key},false)==r.technologies[2],'second subsystem gated')
check(r.missing_technology(force,{p.components[1].key},true)==r.core_technology,'core gated')
-- Mock the pipette API; no actual item can be generated by this path.
local pipette=require('scripts.pipette')
local name='ete-thruster-'..p.components[1].key
local player={valid=true,selected={valid=true,surface={platform=true},type='thruster',name=name,quality={name='rare'}},cursor_ghost={name={name='thruster'}}}
game={get_player=function() return player end}; prototypes={item={[name]={place_result={name=name}}}}; log=function() end
pipette.on_player_pipette{player_index=1,item={name='thruster'}}
check(player.cursor_ghost.name==name and player.cursor_ghost.quality=='rare','pipette quality and variant')
player.cursor_ghost={name={name='thruster'}}; player.selected.name='thruster'
pipette.on_player_pipette{player_index=1,item={name='thruster'}}
check(player.cursor_ghost.name.name=='thruster','vanilla pipette untouched')
-- Mock tip prototypes and verify all IDs, dependencies and trigger structures.
function table.deepcopy(t) if type(t)~='table' then return t end; local out={}; for k,v in pairs(t) do out[k]=table.deepcopy(v) end; return out end
local tech={}; for _,id in ipairs(r.technologies) do tech[id]={effects={}} end
data={raw={technology=tech,thruster={thruster={factoriopedia_simulation={init='-- sample'}},['ete-thruster-vulcanus-combustion-liner']={factoriopedia_simulation={init='-- sample'}}},['tips-and-tricks-item']={}}}
function data:extend(items) for _,v in ipairs(items) do self.raw[v.type]=self.raw[v.type] or {}; assert(not self.raw[v.type][v.name]); self.raw[v.type][v.name]=v end end
require('prototypes.tips-and-tricks')
local tips=data.raw['tips-and-tricks-item']; local n=0
for id,tip in pairs(tips) do n=n+1; check(tip.starting_status=='unlocked' and not tip.dependencies and not tip.trigger,'documentation always visible '..id); if tip.image then local asset=tip.image:gsub('^__experimental%-thruster%-engine%-ering%-assets__/','../assets/'); local file=assert(io.open(asset,'rb')); file:close(); check(not asset:find('engineering-schematic',1,true),'no atlas in tips') end end
check(n==7,'seven tips')
for _,id in ipairs({'performance','blueprints'}) do
  local scene=tips['ete-engineering-guide-'..id].simulation
  check(scene and scene.update and load(scene.update)~=nil,'simulation update compiles '..id)
end
-- Exercise the exact surface=nil failure seen in the 0.5.17 log, including a
-- group containing another entity. Use snapshots to mimic the native API.
local history=require('scripts.construction-history')
local function action(kind,name,surface,x)
  return {type=kind,surface_index=surface,target={name=name,position={x=x,y=18.5},quality='rare'}}
end
local old=action('built-entity','thruster',2,-24)
local other=action('built-entity','pipe',2,-20)
local actions={old,other}; local redo=0
local stack={get_undo_item_count=function() return 1 end,get_redo_item_count=function() return redo end,
  get_undo_item=function() return table.deepcopy(actions) end,remove_undo_action=function(_,index) table.remove(actions,index) end}
helpers={table_to_json=function(a) return a.type..a.target.name..tostring(a.surface_index)..a.target.position.x end}
game.tick=1
local f={}; local player={valid=true,force=f,undo_redo_stack=stack}
local engine={name='thruster',force=f,surface={index=2},position={x=-24,y=18.5},quality={name='rare'}}
local plan=history.prepare_swap(engine,player); check(plan~=nil,'native history candidate')
local invalid=action('built-entity','thruster',nil,-24)
actions={invalid,other,action('removed-entity','thruster',2,-24),action('built-entity',name,2,-24)}
history.finish_swap(plan,{name=name})
check(#actions==2 and actions[1].target.name=='pipe' and actions[2].target.name==name,'native rebind preserves unrelated action')
redo=1; check(history.prepare_swap(engine,player)==nil,'nonempty redo untouched')
print('PASS: '..total..' assertions')
