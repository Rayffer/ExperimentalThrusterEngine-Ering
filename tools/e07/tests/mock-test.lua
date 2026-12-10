-- Exercise real command/tick state machine against a separate deterministic
-- fake engine. This is a harness test, NOT evidence of Factorio physics.
local command,tick,report,platform,engines,fail_flow,fail_thrust,bad_baseline,drift
local base={min_performance={fluid_volume=.1,fluid_usage=.1,effectivity=1},max_performance={fluid_volume=.8,fluid_usage=2,effectivity=.51},type="thruster"}
local performance=require("shared.performance")
local function prototype(modules,prom)
  local function point(p,endpoint)
    local f=performance.multipliers(modules,prom,endpoint)
    return {fluid_volume=p.fluid_volume*f.volume,fluid_usage=p.fluid_usage*f.usage,effectivity=p.effectivity*f.efficiency}
  end
  return {type="thruster",min_performance=point(base.min_performance,"min"),max_performance=point(base.max_performance,"max")}
end
local entities={thruster=base}
local function add(modules,prom)
  table.sort(modules)
  local name="ete-thruster"..(#modules>0 and "-"..table.concat(modules,"-") or "")..(prom and "-promethium" or "")
  entities[name]=prototype(modules,prom)
end
for i,a in ipairs(performance.components) do
  for _,prom in ipairs({false,true}) do
    add({a.key},prom)
    for j=i+1,#performance.components do add({a.key,performance.components[j].key},prom) end
  end
end
add({},true)
local quality={normal={level=0},uncommon={level=1},rare={level=2},epic={level=3},legendary={level=5}}
local function acceleration(v)
  return (v.thrust/(1+v.weight/10000000)-(90*v.speed*v.speed*(v.weight/200)^.8+10000))/v.weight/60
end
local function mock_entity(args)
  local e={valid=true,name=args.name,quality=args.quality,status=1,amounts={0,0}}
  local names={"thruster-fuel","thruster-oxidizer"}
  e.get_fluid_filter=function(i) return {name=names[i]} end
  e.get_fluid_capacity=function(i) return 1000 end
  e.get_fluid=function(i) if e.amounts[i]>0 then return {name=names[i],amount=e.amounts[i]} end end
  e.get_fluid_box_neighbours=function() return {} end
  e.clear_fluid=function(i) e.amounts[i]=0 end
  e.set_fluid=function(i,f) assert(f.name==names[i]);e.amounts[i]=f.amount;return f.amount end
  e.destroy=function() e.valid=false end
  engines[#engines+1]=e
  return e
end
local function make_platform()
  engines={}
  local p={valid=true,hub={valid=true,position={x=0,y=0}},surface={name="lab"},speed=0,weight=200000,paused=false,space_connection="nauvis-vulcanus",name="lab",distance=.25}
  p.surface.set_tiles=function(tiles) assert(#tiles==480);p.weight=p.weight+36000 end
  p.surface.create_entity=mock_entity
  p.surface.find_entities_filtered=function() return {} end
  p.destroy=function() p.valid=false end
  platform=p
  return p
end
local player={admin=true,force={create_space_platform=make_platform}}
commands={add_command=function(_,_,cb) command=cb end}
script={active_mods={base="2.1.26"},on_event=function(_,cb) tick=cb end}
defines={direction={north=0},events={on_tick=1}}
prototypes={entity=entities,quality=quality,mod_data={["ete-e07-physics"]={data={expression="mock"}}},get_entity_filtered=function() return entities end}
helpers={game_version="2.1.26",evaluate_expression=function(_,v) return acceleration(v) end,table_to_json=function(x) report=x;return "mock" end,write_file=function() end}
game={tick=0,get_player=function() return player end,is_multiplayer=function() return false end,print=function() end}
storage={}
dofile("control.lua")
local function advance()
  if platform and platform.valid and storage.run then
    local impulse=0
    for _,e in ipairs(engines) do if e.valid then
      local f=math.min(e.amounts[1],e.amounts[2])/1000
      if f>0 then
        local p=entities[e.name];local a,b=p.min_performance,p.max_performance
        local t=math.max(0,math.min(1,(f-a.fluid_volume)/(b.fluid_volume-a.fluid_volume)))
        local u=(a.fluid_usage+(b.fluid_usage-a.fluid_usage)*t)*(1+quality[e.quality].level*.3)
        local eff=a.effectivity+(b.effectivity-a.effectivity)*t
        local loss=math.min(e.amounts[1],e.amounts[2],u*(fail_flow and 1.15 or 1))
        for i=1,2 do e.amounts[i]=e.amounts[i]-loss end
        impulse=impulse+u*eff*100000*(fail_thrust and 1.2 or 1)
      end
    end end
    local delta=acceleration{thrust=impulse,speed=platform.speed,weight=platform.weight}
    if bad_baseline then delta=delta+.01 end
    if drift then delta=delta+game.tick*1e-5 end
    platform.speed=platform.speed+delta
  end
  game.tick=game.tick+1;tick()
end
local function run(mode)
  command{player_index=1,parameter=mode}
  local n=0
  while storage.run do advance();n=n+1;assert(n<40000,"Timeout") end
  assert(report.status=="complete",report.error)
  assert(#report.results==report.planned_cases)
  return report
end
local function stats(r)
  local s={flow=0,force=0,inconclusive=0,inverse=0}
  for _,c in ipairs(r.results) do
    if c.flow_status~="pass" then s.flow=s.flow+1 end
    if c.thrust_status=="mismatch" then s.force=s.force+1 end
    if c.thrust_status=="inconclusive" then s.inconclusive=s.inconclusive+1 end
    if c.inverse_mode and c.inverse_status~="pass" then s.inverse=s.inverse+1 end
  end
  return s
end
local q=run("quick");local s=stats(q);assert(s.flow==0 and s.force==0 and s.inconclusive==0 and s.inverse==0)
print("Mock quick suite: "..#q.results.." cases x 3 samples passed")
local full=run("full");s=stats(full);assert(s.flow==0 and s.force==0 and s.inconclusive==0 and s.inverse==0)
print("Mock full suite: "..#full.results.." cases x 3 samples passed")
fail_flow=true;q=run("quick");s=stats(q);assert(s.flow>0 and s.force==0);fail_flow=false
fail_thrust=true;q=run("quick");s=stats(q);assert(s.force>0 and s.flow==0);fail_thrust=false
bad_baseline=true;q=run("quick");s=stats(q);assert(s.inconclusive==#q.results and s.flow==0);bad_baseline=false
command{player_index=1,parameter="quick"};advance();command{player_index=1,parameter="stop"};assert(report.status=="cancelled" and not platform.valid and not storage.run)
print("Fault injection, inconclusive baseline and cancellation passed")
bad_baseline=true;local c=run("confirm");s=stats(c);assert(#c.results==72 and s.flow==0 and s.force==0 and s.inconclusive==0)
local weights,speeds={},{};for _,r in ipairs(c.results) do assert(r.differential_baseline_ok and not r.samples[1].absolute_baseline_ok);weights[r.baseline.weight]=true;speeds[r.baseline.speed_before]=true end
local n=0;for _ in pairs(weights) do n=n+1 end;assert(n==2);n=0;for _ in pairs(speeds) do n=n+1 end;assert(n==3)
fail_thrust=true;c=run("confirm");s=stats(c);assert(s.force==72 and s.inconclusive==0);fail_thrust=false;bad_baseline=false
drift=true;c=run("confirm");s=stats(c);assert(s.inconclusive==72);drift=false
print("Differential confirmation: 72 cases, 2 masses, 3 speeds; force faults and reference drift detected")
