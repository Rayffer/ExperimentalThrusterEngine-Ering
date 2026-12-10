-- E07: companion mod. Run only on a disposable single-player save.
-- No ETE GUI, discoveries, or production curves are modified.
local curve=require("shared.performance-curve")
local arrays=require("shared.thruster-array")
local constraints=require("shared.operating-constraints")
local calc=require("shared.measurement")
local FILE="ete-e07/report.json"
local CONFIRM_FILE="ete-e07/confirm-report.json"
local function notify(s) game.print("[ETE E07] "..s) end
local function save(s,state,err)
  s.report.status=state;s.report.error=err;s.report.updated_tick=game.tick
  local summary={completed=#s.report.results,planned=s.report.planned_cases,flow_pass=0,flow_mismatch=0,thrust_pass=0,thrust_mismatch=0,thrust_inconclusive=0,inverse_pass=0,inverse_mismatch=0,inverse_inconclusive=0}
  for _,r in ipairs(s.report.results) do
    summary["flow_"..r.flow_status]=summary["flow_"..r.flow_status]+1
    summary["thrust_"..r.thrust_status]=summary["thrust_"..r.thrust_status]+1
    if r.inverse_status then summary["inverse_"..r.inverse_status]=summary["inverse_"..r.inverse_status]+1 end
  end
  s.report.summary=summary
  helpers.write_file(s.report.mode=="confirm" and CONFIRM_FILE or FILE,helpers.table_to_json(s.report),false)
end
local function finish(state,err)
  local s=storage.run;if not s then return end
  if s.platform and s.platform.valid then pcall(function() s.platform.paused=true;s.platform.destroy(1) end) end
  storage.run=nil
  save(s,state,err)
  local q=s.report.summary
  notify(state..(err and (": "..err) or "")..". Flow: "..q.flow_pass.." pass, "..q.flow_mismatch.." mismatch; thrust: "..q.thrust_pass.." pass, "..q.thrust_mismatch.." mismatch, "..q.thrust_inconclusive.." inconclusive. Report: script-output/"..(s.report.mode=="confirm" and CONFIRM_FILE or FILE))
end
local function case_list(quick,confirm)
  local names={"thruster"};local engineered={}
  for name,p in pairs(prototypes.get_entity_filtered{{filter="type",type="thruster"}}) do
    if name:sub(1,13)=="ete-thruster-" then engineered[#engineered+1]=name end
  end
  table.sort(engineered)
  assert(#engineered==21,"Expected 21 ETE thrusters; found "..#engineered)
  if quick or confirm then
    local standard,resonant
    for _,name in ipairs(engineered) do
      if name:find("promethium",1,true) then resonant=resonant or name else standard=standard or name end
    end
    names[#names+1]=assert(standard,"Missing standard design")
    names[#names+1]=assert(resonant,"Missing resonant design")
  else for _,name in ipairs(engineered) do names[#names+1]=name end end
  local qnames={"normal","uncommon","rare","epic","legendary"};local cases={}
  if confirm then
    for _,heavy in ipairs({false,true}) do
      for _,speed in ipairs({.25,.5,1}) do
        for _,n in ipairs(names) do
          local c=assert(curve.read_curve(prototypes.entity[n]))
          for _,q in ipairs({"normal","legendary"}) do
            for _,f in ipairs({.5,.8}) do
              cases[#cases+1]={name=n,q=q,level=prototypes.quality[q].level,n=1,f=f,oxidizer=f,curve=c,speed=speed,heavy=heavy}
            end
          end
        end
      end
    end
    return cases
  end
  local function inverse(n,q,level,c,count)
    local ac=arrays.curve(c,count)
    for _,mode in ipairs({"consumption","thrust"}) do
      local model=constraints.prepare(ac,level,mode)
      local target=model.maximum*.65
      local result=constraints.solve(model,target)
      if result and result.fill>0 then
        cases[#cases+1]={name=n,q=q,level=level,n=count,f=result.fill,oxidizer=result.fill,curve=c,inverse_mode=mode,inverse_target=target}
      end
    end
  end
  for _,n in ipairs(names) do
    for _,q in ipairs(qnames) do
      if not quick or q=="normal" or q=="legendary" then
        local quality=assert(prototypes.quality[q],"Missing quality "..q)
        local c=assert(curve.read_curve(prototypes.entity[n]))
        local peak=curve.find_peak_thrust(c,quality.level)
        local fills=quick and {0,.1,.5,.8,1} or calc.targets(c,peak)
        for _,f in ipairs(fills) do cases[#cases+1]={name=n,q=q,level=quality.level,n=1,f=f,oxidizer=f,curve=c} end
        -- Unequal propellant fill: lower buffer should determine performance.
        cases[#cases+1]={name=n,q=q,level=quality.level,n=1,f=.3,oxidizer=.8,curve=c}
        cases[#cases+1]={name=n,q=q,level=quality.level,n=1,f=.8,oxidizer=.3,curve=c}
        cases[#cases+1]={name=n,q=q,level=quality.level,n=1,f=.5,oxidizer=0,curve=c}
        inverse(n,q,quality.level,c,1)
      end
    end
  end
  -- Actual physical sets, not just multiplying a single result.
  for _,n in ipairs({"thruster",names[#names]}) do
    local c=assert(curve.read_curve(prototypes.entity[n]))
    for _,count in ipairs({2,4}) do
      for _,f in ipairs({.1,.5,.9}) do
        cases[#cases+1]={name=n,q="normal",level=0,n=count,f=f,oxidizer=f,curve=c}
      end
      inverse(n,"normal",0,c,count)
    end
  end
  return cases
end
local function setup(s,player)
  local p=assert(player.force.create_space_platform{name="ETE E07 laboratory "..game.tick,planet="nauvis",starter_pack="space-platform-starter-pack"},"Cannot create laboratory platform")
  s.platform=p
  local hub=p.hub or p.apply_starter_pack(true);assert(hub and hub.valid,"Starter pack not applied")
  hub.destructible=false
  local x,y=math.floor(hub.position.x),math.floor(hub.position.y)
  s.x=x;s.y=y+12.5
  local tiles={}
  for i=x-12,x+11 do for j=y-5,y+14 do tiles[#tiles+1]={name="space-platform-foundation",position={i,j}} end end
  p.surface.set_tiles(tiles,true,false,false,false)
  s.width=24;s.height=20
  p.schedule={current=2,records={{station="nauvis"},{station="vulcanus"}}}
  p.paused=false
  s.report.platform=p.name
  s.report.platform_surface=p.surface.name
end
local function install(s,c)
  if c.heavy and not s.heavy then
    local hub=s.platform.hub;local x,y=math.floor(hub.position.x),math.floor(hub.position.y)
    local tiles={}
    for i=x-12,x+11 do for j=y-25,y-6 do tiles[#tiles+1]={name="space-platform-foundation",position={i,j}} end end
    s.platform.surface.set_tiles(tiles,true,false,false,false)
    s.height=40;s.heavy=true
  end
  local key=c.name.."/"..c.q.."/"..c.n
  if key==s.engine_key then return end
  for _,e in ipairs(s.engines or {}) do if e.valid then e.destroy{raise_destroy=false} end end
  s.engines={}
  for i=1,c.n do
    local x=s.x+(i-(c.n+1)/2)*6
    local e=assert(s.platform.surface.create_entity{name=c.name,position={x,s.y},direction=defines.direction.north,force=s.platform.force,quality=c.q,raise_built=false},"Cannot place "..key)
    e.destructible=false
    s.engines[#s.engines+1]=e
  end
  s.engine_key=key;s.baseline=nil;s.settle=0
end
local function read_engine(e)
  assert(e.valid,"Laboratory engine disappeared")
  local f,o
  for i=1,2 do
    local filter=e.get_fluid_filter(i)
    if not filter then local fp=e.get_fluid_box_prototype(i);filter=fp and fp.filter end
    local name=filter and filter.name
    local capacity=e.get_fluid_capacity(i)
    assert(capacity and capacity>0,"Invalid buffer capacity")
    local fluid=e.get_fluid(i)
    local v={index=i,capacity=capacity,amount=fluid and fluid.amount or 0,name=fluid and fluid.name or name}
    if name=="thruster-fuel" or v.name=="thruster-fuel" then f=v
    elseif name=="thruster-oxidizer" or v.name=="thruster-oxidizer" then o=v end
    -- Guard against accidental connection to a pipe or another engine.
    for _,neighbour in pairs(e.get_fluid_box_neighbours(i) or {}) do
      error("Unexpected connected fluid box")
    end
  end
  assert(f and o,"Could not identify both propellant storages")
  return {fuel=f,oxidizer=o}
end
local function fill_engines(s,c,blank)
  local before={}
  for i,e in ipairs(s.engines) do
    local b=read_engine(e)
    for _,field in ipairs({"fuel","oxidizer"}) do
      local v=b[field];local f=blank and 0 or (field=="fuel" and c.f or c.oxidizer)
      if f==0 then e.clear_fluid(v.index) else e.set_fluid(v.index,{name=v.name,amount=f*v.capacity}) end
    end
    before[i]=read_engine(e)
  end
  return before
end
local function evaluate_acceleration(s,obs,thrust)
  return helpers.evaluate_expression(s.report.acceleration_expression,{speed=obs.speed,weight=obs.weight,width=s.width,height=s.height,thrust=thrust})
end
local function arm(s,c,blank)
  local p=s.platform
  assert(p.valid and p.hub and p.hub.valid,"Laboratory platform lost")
  local before=fill_engines(s,c,blank)
  -- Stay in the same part of the route, avoid arrival and speed-limit clamps.
  p.distance=.25;p.speed=c.speed or .5
  s.obs={tick=game.tick,speed=p.speed,weight=p.weight,buffers=before,blank=blank}
end
local function capture(s,c)
  local p=s.platform;local obs=s.obs
  assert(game.tick==obs.tick+1,"Non-consecutive measurement ticks")
  assert(p.space_connection and not p.paused,"Platform is no longer travelling")
  local mass_stable=math.abs(p.weight-obs.weight)<.01
  local r={tick=obs.tick,weight=obs.weight,weight_after=p.weight,mass_stable=mass_stable,speed_before=obs.speed,speed_after=p.speed,delta_speed=p.speed-obs.speed,engines={},fuel_us=0,oxidizer_us=0,predicted_flow_us=0,predicted_thrust_gn=0}
  for i,e in ipairs(s.engines) do
    local b=obs.buffers[i];local a=read_engine(e)
    local fill=math.min(b.fuel.amount/b.fuel.capacity,b.oxidizer.amount/b.oxidizer.capacity)
    local prediction=assert(curve.evaluate(c.curve,fill,c.level))
    local fuel=(b.fuel.amount-a.fuel.amount)*60;local ox=(b.oxidizer.amount-a.oxidizer.amount)*60
    r.engines[i]={before=b,after=a,fill=fill,status=e.status,fuel_us=fuel,oxidizer_us=ox,predicted_flow_us=prediction.consumption,predicted_thrust_gn=prediction.thrust,predicted_effectivity=prediction.efficiency}
    r.fuel_us=r.fuel_us+fuel;r.oxidizer_us=r.oxidizer_us+ox
    r.predicted_flow_us=r.predicted_flow_us+prediction.consumption;r.predicted_thrust_gn=r.predicted_thrust_gn+prediction.thrust
  end
  if obs.blank then
    r.expected_zero_delta=evaluate_acceleration(s,obs,0)
    return r
  end
  local baseline=assert(s.baseline)
  local baseline_matches=math.abs(baseline.weight-obs.weight)<.01 and math.abs(baseline.speed_before-obs.speed)<1e-9
  r.baseline_matches=baseline_matches
  r.baseline_delta=baseline.delta_speed;r.expected_zero_delta=baseline.expected_zero_delta
  local gn,raw,reason=calc.infer(function(t) return evaluate_acceleration(s,obs,t) end,r.delta_speed,baseline.delta_speed)
  r.measured_thrust_gn=gn
  if gn then r.raw_impulse=raw else r.thrust_error=raw or reason end
  local flow_tol=calc.flow_absolute_tolerance*c.n
  r.flow_ok=calc.close(r.fuel_us,r.predicted_flow_us,flow_tol) and calc.close(r.oxidizer_us,r.predicted_flow_us,flow_tol)
  for _,e in ipairs(r.engines) do
    r.flow_ok=r.flow_ok and calc.close(e.fuel_us,e.predicted_flow_us,calc.flow_absolute_tolerance) and calc.close(e.oxidizer_us,e.predicted_flow_us,calc.flow_absolute_tolerance)
  end
  -- Baseline verifies the API's velocity units and update timing. If it does
  -- not agree with the engine expression, the force estimate is inconclusive.
  r.absolute_baseline_ok=math.abs(baseline.delta_speed-baseline.expected_zero_delta)<=math.max(1e-7,.02*math.abs(baseline.expected_zero_delta))
  r.baseline_ok=baseline_matches and mass_stable and baseline.mass_stable and r.absolute_baseline_ok
  if s.report.mode=="confirm" then
    -- Absolute drag is not used by the differential inference. Require an
    -- independent blank before AND after the active samples, at the same
    -- speed and mass; the second blank is checked before classifying a case.
    r.baseline_ok=baseline_matches and mass_stable and baseline.mass_stable and baseline.fuel_us==0 and baseline.oxidizer_us==0
  end
  r.thrust_ok=r.baseline_ok and r.measured_thrust_gn~=nil and calc.close(r.measured_thrust_gn,r.predicted_thrust_gn,calc.thrust_absolute_tolerance*c.n) or false
  if r.measured_thrust_gn and r.fuel_us>0 then r.measured_effectivity=r.measured_thrust_gn/(.1*r.fuel_us) end
  if c.inverse_mode=="consumption" then
    r.inverse_ok=calc.close(r.fuel_us,c.inverse_target,flow_tol) and calc.close(r.oxidizer_us,c.inverse_target,flow_tol)
  elseif c.inverse_mode=="thrust" and r.baseline_ok and r.measured_thrust_gn then
    r.inverse_ok=calc.close(r.measured_thrust_gn,c.inverse_target,calc.thrust_absolute_tolerance*c.n)
  end
  return r
end
local function complete_case(s,c)
  local result={name=c.name,quality=c.q,level=c.level,count=c.n,target_fuel_fill=c.f,target_oxidizer_fill=c.oxidizer,curve=c.curve,baseline=s.baseline,baseline_after=s.baseline_after,target_speed=c.speed,heavy=c.heavy,samples=s.samples,inverse_mode=c.inverse_mode,inverse_target=c.inverse_target}
  local ok,force_ok,baseline_ok=true,true,true
  for _,sample in ipairs(s.samples) do ok=ok and sample.flow_ok;force_ok=force_ok and sample.thrust_ok;baseline_ok=baseline_ok and sample.baseline_ok and sample.measured_thrust_gn~=nil end
  if s.report.mode=="confirm" then
    local b,z=s.baseline,s.baseline_after
    result.differential_baseline_ok=z and z.mass_stable and z.fuel_us==0 and z.oxidizer_us==0 and math.abs(z.weight-b.weight)<.01 and math.abs(z.speed_before-b.speed_before)<1e-9 and math.abs(z.delta_speed-b.delta_speed)<=1e-7 or false
    baseline_ok=baseline_ok and result.differential_baseline_ok
  end
  result.flow_status=ok and "pass" or "mismatch"
  result.thrust_status=not baseline_ok and "inconclusive" or force_ok and "pass" or "mismatch"
  if c.inverse_mode then
    local valid,passes=true,true
    for _,sample in ipairs(s.samples) do valid=valid and sample.inverse_ok~=nil;passes=passes and sample.inverse_ok end
    result.inverse_status=not valid and "inconclusive" or passes and "pass" or "mismatch"
  end
  s.report.results[#s.report.results+1]=result
  s.index=s.index+1;s.settle=0;s.baseline=nil;s.samples=nil;s.baseline_after=nil;s.post_blank=nil
  if #s.report.results%50==0 then notify(#s.report.results.." / "..#s.cases.." cases") end
  if #s.report.results%200==0 then save(s,"running") end
end
local function update(s)
  local c=s.cases[s.index]
  if not c then finish("complete");return end
  local p=s.platform;assert(p and p.valid,"Laboratory lost")
  -- Remove only asteroids on our own temporary platform, never on a player ship.
  if game.tick%30==0 then for _,a in pairs(p.surface.find_entities_filtered{type="asteroid"}) do a.destroy() end end
  install(s,c)
  if not p.space_connection then
    -- Some 2.1 versions expose a writable connection, others require schedule.
    if not s.departure_tick then
      s.departure_tick=game.tick
      fill_engines(s,c,false)
      for _,e in ipairs(s.engines) do local b=read_engine(e);e.set_fluid(b.fuel.index,{name="thruster-fuel",amount=b.fuel.capacity});e.set_fluid(b.oxidizer.index,{name="thruster-oxidizer",amount=b.oxidizer.capacity}) end
      p.paused=false
      pcall(function() p.space_connection="nauvis-vulcanus" end)
      pcall(function() p.get_schedule().go_to_station(2) end)
    end
    assert(game.tick-s.departure_tick<1800,"Could not depart Nauvis; check route availability and Factorio version")
    return
  end
  -- Capture previous arm; discard two ticks after each fluid-mode change to
  -- allow cached status/thrust to settle. Then record three independent ticks.
  if s.obs then
    local r=capture(s,c);s.obs=nil
    if s.settle<2 then s.settle=s.settle+1
    elseif s.post_blank then
      s.baseline_after=r;complete_case(s,c);return
    elseif not s.baseline then
      s.baseline=r;s.settle=0;s.samples={}
    else
      s.samples[#s.samples+1]=r
      if #s.samples==3 then
        if s.report.mode=="confirm" then s.post_blank=true;s.settle=0
        else complete_case(s,c);return end
      end
    end
  end
  arm(s,c,s.baseline==nil or s.post_blank==true)
end
commands.add_command("ete-e07","Development only: /ete-e07 quick|full|confirm|stop",function(event)
  local p=event.player_index and game.get_player(event.player_index)
  if not p or not p.admin or game.is_multiplayer() then return end
  if event.parameter=="stop" then finish("cancelled");return end
  if storage.run then notify("Already running; /ete-e07 stop to cancel.");return end
  if event.parameter~="quick" and event.parameter~="full" and event.parameter~="confirm" then notify("Use /ete-e07 quick, full or confirm on a disposable save.");return end
  local s={index=1,report={format=1,game_version=helpers.game_version,mods={},mode=event.parameter,started_tick=game.tick,results={}}}
  storage.run=s
  local ok,err=pcall(function()
    for n,v in pairs(script.active_mods) do s.report.mods[n]=v end
    local data=assert(prototypes.mod_data["ete-e07-physics"],"Missing physics metadata")
    s.report.acceleration_expression=assert(data.data.expression,"Missing acceleration expression")
    -- Prefer the runtime constant if this build exposes it: another mod may
    -- have modified it after our data-final-fixes.
    local ok,expression=pcall(function() return prototypes.utility_constants.space_platform_acceleration_expression end)
    if ok and type(expression)=="string" then s.report.acceleration_expression=expression end
    s.report.tolerances={relative=calc.relative_tolerance,flow_absolute_us_per_engine=calc.flow_absolute_tolerance,thrust_absolute_gn_per_engine=calc.thrust_absolute_tolerance}
    s.report.impulse_to_gn=60/1000000
    s.cases=case_list(event.parameter=="quick",event.parameter=="confirm");s.report.planned_cases=#s.cases
    setup(s,p);save(s,"running");notify("Laboratory started: "..#s.cases.." cases. Use /ete-e07 stop to cancel.")
  end)
  if not ok then finish("error",tostring(err)) end
end)
script.on_event(defines.events.on_tick,function()
  local s=storage.run;if not s then return end
  local ok,err=pcall(update,s)
  if not ok then finish("error",tostring(err)) end
end)
