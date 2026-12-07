-- Observe native history and attach ETE metadata to exact existing actions only.
local M={}
local function get(o,k)
  if o==nil then return nil end
  local ok,v=pcall(function() return o[k] end)
  if ok then return v end
end
local function call(o,k,...)
  local fn=get(o,k)
  if type(fn)~="function" then return nil end
  local ok,v=pcall(fn,...)
  if ok then return v end
end
local function fmt(v) return tostring(v==nil and "?" or v) end
local function write(s) log("[ETE history] tick="..fmt(game.tick).." "..s) end
-- Read the live map setting; no cached state to synchronise on load.
function M.verbose()
  local setting=get(get(settings,"global"),"ete-verbose-diagnostics")
  return get(setting,"value")==true
end
function M.trace(s)
  if M.verbose() then write(s) end
end
local function relevant(n)
  return type(n)=="string" and (n=="thruster" or n:find("ete-thruster-",1,true)==1)
end
local function design(tags)
  if type(tags)~="table" then return "-" end
  local parts={}
  for _,v in ipairs(type(tags.ete_modules)=="table" and tags.ete_modules or {}) do
    if type(v)=="string" then parts[#parts+1]=v end
  end
  if tags.ete_promethium==true then parts[#parts+1]="promethium" end
  if #parts==0 then return "-" end
  return table.concat(parts,"+")
end
local function coords(p)
  if not p then return "?" end
  return fmt(p.x)..","..fmt(p.y)
end
local function snapshot(player, prefix)
  local stack=get(player,"undo_redo_stack")
  if not stack then write(prefix.." stack unavailable"); return end
  local u=call(stack,"get_undo_item_count")
  local r=call(stack,"get_redo_item_count")
  write(prefix.." player="..fmt(get(player,"index")).." undo="..fmt(u).." redo="..fmt(r))
  for _,kind in ipairs({"undo","redo"}) do
    local count=kind=="undo" and u or r
    if type(count)=="number" then
      for i=1,math.min(count,2) do
        local actions=call(stack,"get_"..kind.."_item",i)
        if type(actions)=="table" then
          write(prefix.." "..kind.."["..i.."] actions="..#actions)
          local shown=0
          for j,a in ipairs(actions) do
            local t=a.target
            if t and relevant(t.name) and shown<24 then
              shown=shown+1
              write(prefix.." "..kind.."["..i..":"..j.."] "..fmt(a.type).." name="..t.name.." surface="..fmt(a.surface_index).." position="..coords(t.position).." quality="..fmt(t.quality or "normal").." design="..design((a.tags and a.tags.ete_design) or t.tags))
            end
          end
        end
      end
    end
  end
end
local function entity_at(surface,p,force)
  local list=call(surface,"find_entities_filtered",{position=p,type={"thruster","entity-ghost"},force=force})
  local items={}
  if type(list)=="table" then
    for _,e in ipairs(list) do
      local ep=get(e,"position")
      if get(e,"valid") and ep and math.abs(ep.x-p.x)<0.001 and math.abs(ep.y-p.y)<0.001 then
        local ghost=get(e,"type")=="entity-ghost"
        local n=ghost and get(e,"ghost_name") or get(e,"name")
        if relevant(n) then
          items[#items+1]=(ghost and "ghost:" or "entity:")..n.." unit="..fmt(get(e,"unit_number")).." quality="..fmt(get(get(e,"quality"),"name")).." deconstruct="..fmt(call(e,"to_be_deconstructed")).." design="..(ghost and design(get(e,"tags")) or "-")
        end
      end
    end
  end
  table.sort(items)
  return #items>0 and table.concat(items," | ") or "none"
end
function M.placement(e,player,tags,stage)
  if not M.verbose() then return end
  if not get(e,"valid") then return end
  local n=get(e,"type")=="entity-ghost" and get(e,"ghost_name") or get(e,"name")
  if not relevant(n) then return end
  write(stage.." name="..n.." surface="..fmt(get(get(e,"surface"),"index")).." position="..coords(get(e,"position")).." unit="..fmt(get(e,"unit_number")).." design="..design(tags))
  if get(player,"valid") then snapshot(player,stage) end
end
function M.swap(surface,p,old_name,old_unit,new,player,method)
  if not M.verbose() then return end
  if not get(new,"valid") then return end
  write("swap "..old_name.." unit="..fmt(old_unit).." -> "..fmt(new.name).." unit="..fmt(new.unit_number).." surface="..fmt(surface.index).." position="..coords(p).." method="..fmt(method))
  if get(player,"valid") then snapshot(player,"swap") end
end
function M.applied(event,kind)
  if not M.verbose() then return end
  local player=game.get_player(event.player_index)
  if not get(player,"valid") then return end
  local targets={}
  for _,a in ipairs(event.actions or {}) do
    local t=a.target
    local surface=a.surface_index and game.surfaces[a.surface_index]
    if t and relevant(t.name) and t.position and get(surface,"platform") then
      targets[#targets+1]={surface_index=a.surface_index,position={x=t.position.x,y=t.position.y}}
      write(kind.." action="..fmt(a.type).." target="..t.name.." surface="..fmt(a.surface_index).." position="..coords(t.position).." quality="..fmt(t.quality or "normal").." design="..design((a.tags and a.tags.ete_design) or t.tags).." live="..entity_at(surface,t.position,player.force))
    end
  end
  if #targets==0 and not get(get(player,"surface"),"platform") then return end
  write(kind.." event actions="..#(event.actions or {}).." thruster actions="..#targets)
  snapshot(player,kind)
  storage.ete_history_observations=storage.ete_history_observations or {}
  storage.ete_history_observations[#storage.ete_history_observations+1]={tick=event.tick,player_index=event.player_index,kind=kind,targets=targets}
end
function M.after_tick(event)
  local observations=storage.ete_history_observations
  if not observations or #observations==0 then return end
  if not M.verbose() then storage.ete_history_observations=nil; return end
  local keep={}
  for _,o in ipairs(observations) do
    if event.tick<=o.tick then keep[#keep+1]=o else
      local p=game.get_player(o.player_index)
      if get(p,"valid") then
        snapshot(p,o.kind.." next-tick")
        for _,t in ipairs(o.targets) do
          local surface=game.surfaces[t.surface_index]
          if get(surface,"valid") then write(o.kind.." next-tick surface="..t.surface_index.." position="..coords(t.position).." live="..entity_at(surface,t.position,p.force)) end
        end
      end
    end
  end
  storage.ete_history_observations=keep
end
-- Only write one namespaced tag, never alter native targets or stack length.
local TAG="ete_design"
local function quality_name(q) return type(q)=="string" and q or get(q,"name") or "normal" end
local function same_position(a,b)
  return a and b and math.abs(a.x-b.x)<0.001 and math.abs(a.y-b.y)<0.001
end
local function same_target(a,name,surface,p,quality,kind)
  local t=a.target
  return a.type==kind and t and t.name==name and a.surface_index==surface and
    same_position(t.position,p) and quality_name(t.quality)==quality
end
-- Select the most recent construction at this exact location. Never cross a
-- later removal or another construction there, and never mutate a live redo stack.
function M.redo_pending(player)
  return get(player,"valid") and (call(get(player,"undo_redo_stack"),"get_redo_item_count") or 0)>0
end
function M.prepare_swap(entity,player)
  if not get(player,"valid") or entity.force~=player.force then return nil end
  local stack=get(player,"undo_redo_stack")
  if call(stack,"get_redo_item_count")~=0 then return nil end
  local count=call(stack,"get_undo_item_count") or 0
  local name,surface,p,q=entity.name,entity.surface.index,entity.position,quality_name(entity.quality)
  for i=1,count do
    local actions=call(stack,"get_undo_item",i) or {}
    local match,conflict
    for j,a in ipairs(actions) do
      local t=a.target
      if t and relevant(t.name) and a.surface_index==surface and same_position(t.position,p) then
        if same_target(a,name,surface,p,q,"built-entity") and not match then match=j else conflict=true end
      end
    end
    if conflict then return nil end
    if match then
      M.trace("rebind candidate undo["..i..":"..match.."] name="..name.." actions="..#actions)
      return {stack=stack,index=i,action=match,count=count,actions=actions,name=name,surface=surface,position=p,quality=q}
    end
  end
end
-- Native fast replacement may add a built action and a removed action, or
-- may update the existing action itself. Remove only verified redundant actions.
function M.finish_swap(plan,new)
  if not plan then return end
  local stack,i=plan.stack,plan.index
  if call(stack,"get_undo_item_count")~=plan.count or call(stack,"get_redo_item_count")~=0 then
    write("rebind skipped: stack counts changed"); return
  end
  local actions=call(stack,"get_undo_item",i) or {}
  local built,old,removed={},{},{}
  for j,a in ipairs(actions) do
    if same_target(a,new.name,plan.surface,plan.position,plan.quality,"built-entity") then built[#built+1]=j
    elseif same_target(a,plan.name,plan.surface,plan.position,plan.quality,"built-entity") or
        (j==plan.action and a.surface_index==nil and a.type=="built-entity" and a.target and
         a.target.name==plan.name and same_position(a.target.position,plan.position) and
         quality_name(a.target.quality)==plan.quality) then old[#old+1]=j
    elseif same_target(a,plan.name,plan.surface,plan.position,plan.quality,"removed-entity") then removed[#removed+1]=j end
  end
  if #built~=1 or #old>1 or #removed>1 or #actions-#old-#removed~=#plan.actions then
    write("rebind skipped: unexpected actions old="..#old.." new="..#built.." removed="..#removed.." total="..#actions); return
  end
  -- Verify all other actions remain identical, in their original order.
  local function equivalent(a,b)
    local ok,x,y=pcall(function() return helpers.table_to_json(a),helpers.table_to_json(b) end)
    return ok and x==y
  end
  local excluded={[built[1]]=true}
  for _,j in ipairs(old) do excluded[j]=true end
  for _,j in ipairs(removed) do excluded[j]=true end
  local before,after={},{}
  for j,a in ipairs(plan.actions) do if j~=plan.action then before[#before+1]=a end end
  for j,a in ipairs(actions) do if not excluded[j] then after[#after+1]=a end end
  if #before~=#after then write("rebind skipped: unrelated count changed"); return end
  for j,a in ipairs(before) do if not equivalent(a,after[j]) then write("rebind skipped: unrelated action changed"); return end end
  local fn=get(stack,"remove_undo_action")
  if type(fn)~="function" then return end
  local redundant={}
  for _,j in ipairs(old) do redundant[#redundant+1]=j end
  for _,j in ipairs(removed) do redundant[#redundant+1]=j end
  table.sort(redundant,function(a,b) return a>b end)
  for _,j in ipairs(redundant) do
    local ok,err=pcall(fn,i,j)
    if not ok then write("rebind remove failed: "..fmt(err)); return end
  end
  local final=call(stack,"get_undo_item",i) or {}
  local hits=0
  for _,a in ipairs(final) do
    if same_target(a,new.name,plan.surface,plan.position,plan.quality,"built-entity") then hits=hits+1 end
  end
  if #final~=#plan.actions or hits~=1 then
    write("rebind post-check failed: actions="..#final.." new="..hits); return
  end
  M.trace("rebind verified undo["..i.."] name="..new.name.." removed="..#redundant)
end
local function tag_existing(player,kind,action_type,name,surface,p,quality,tags)
  if not get(player,"valid") or design(tags)=="-" then return false end
  local stack=get(player,"undo_redo_stack")
  local actions=call(stack,"get_"..kind.."_item",1)
  local match
  for i,a in ipairs(actions or {}) do
    if same_target(a,name,surface,p,quality,action_type) then
      if match then return false end -- ambiguous: do not touch it
      match=i
    end
  end
  if not match then return false end
  local fn=get(stack,"set_"..kind.."_tag")
  if type(fn)~="function" then return false end
  local own={ete_modules={},ete_promethium=tags.ete_promethium==true}
  for _,key in ipairs(type(tags.ete_modules)=="table" and tags.ete_modules or {}) do
    if type(key)=="string" then own.ete_modules[#own.ete_modules+1]=key end
  end
  local ok,err=pcall(fn,1,match,TAG,own)
  if ok then M.trace("tag "..kind.."[1:"..match.."] name="..name.." design="..design(tags))
  else M.trace("tag failed "..fmt(err)) end
  return ok
end
function M.remember_design(entity,player,tags)
  if not get(entity,"valid") or not get(player,"valid") or design(tags)=="-" then return false end
  if entity.force~=player.force then return false end
  local name=entity.type=="entity-ghost" and entity.ghost_name or entity.name
  if not relevant(name) then return false end
  return tag_existing(player,"undo","built-entity",name,entity.surface.index,entity.position,quality_name(entity.quality),tags)
end
local function matching_entity(surface,p,force,name,quality,ghost_only)
  local found
  for _,e in ipairs(call(surface,"find_entities_filtered",{position=p,type={"thruster","entity-ghost"},force=force}) or {}) do
    if get(e,"valid") and same_position(e.position,p) and quality_name(e.quality)==quality then
      local ghost=e.type=="entity-ghost"
      if (not ghost_only or ghost) and (ghost and e.ghost_name or e.name)==name then
        if found then return nil end
        found=e
      end
    end
  end
  return found
end
function M.preserve_redo(event,pending_tags)
  local player=game.get_player(event.player_index)
  if not get(player,"valid") then return end
  for _,a in ipairs(event.actions or {}) do
    local t=a.target
    local surface=a.surface_index and game.surfaces[a.surface_index]
    if a.type=="built-entity" and t and t.name=="thruster" and t.position and get(surface,"platform") then
      local q=quality_name(t.quality)
      local tags=(a.tags and a.tags[TAG]) or t.tags
      if design(tags)=="-" then
        local e=matching_entity(surface,t.position,player.force,t.name,q,false)
        if e and e.type~="entity-ghost" then tags=pending_tags(e) end
      end
      if design(tags)~="-" then
        tag_existing(player,"redo","removed-entity",t.name,a.surface_index,t.position,q,tags)
      end
    end
  end
end
function M.restore_redo(event,restore)
  local player=game.get_player(event.player_index)
  if not get(player,"valid") then return end
  for _,a in ipairs(event.actions or {}) do
    local t=a.target
    local surface=a.surface_index and game.surfaces[a.surface_index]
    local tags=(a.tags and a.tags[TAG]) or (t and t.tags)
    if a.type=="removed-entity" and t and t.name=="thruster" and t.position and get(surface,"platform") and design(tags)~="-" then
      local q=quality_name(t.quality)
      local e=matching_entity(surface,t.position,player.force,t.name,q,false)
      if e and restore(e,tags,player) then
        M.trace("redo restored design="..design(tags).." surface="..a.surface_index.." position="..coords(t.position))
      end
    end
  end
end
-- Queue retries may fail repeatedly; log once per replacement pair and reason.
local last_failure={}
function M.replace_failed(old_name,new_name,unit,reason)
  local key=old_name..">"..new_name..":"..reason
  if last_failure[key] then return end
  last_failure[key]=true
  write("fast_replace rejected "..old_name.." -> "..new_name.." unit="..fmt(unit).." reason="..reason)
end
return M
