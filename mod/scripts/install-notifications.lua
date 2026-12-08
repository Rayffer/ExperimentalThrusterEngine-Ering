-- Presentation only. Store plain counts and IDs, never live inventory snapshots.
local M={}
local WINDOW=300
local QUIET=900 -- 15 simulation seconds of an empty queue before completion
local function pref(player,key,default)
  local s=player.mod_settings
  local v=s and s[key]
  return v and v.value or default
end
local function sound(player,finished)
  local mode=pref(player,'ete-install-sound','completed')
  return (mode=='all' or (mode=='completed' and finished)) and defines.print_sound.use_player_settings or defines.print_sound.never
end
local function send(player,msg,finished)
  player.print(msg,{sound=sound(player,finished),skip=defines.print_skip.never})
end
local function sorted_keys(t)
  local keys={}; for k in pairs(t) do keys[#keys+1]=k end; table.sort(keys); return keys
end
-- LocalisedString concatenations are limited to 20 parameters. Nest in chunks.
local function concat(parts)
  if #parts<=19 then local r={''}; for _,p in ipairs(parts) do r[#r+1]=p end; return r end
  local groups={}; for i=1,#parts,19 do local chunk={}; for j=i,math.min(i+18,#parts) do chunk[#chunk+1]=parts[j] end; groups[#groups+1]=concat(chunk) end
  return concat(groups)
end
local function item_cost(paid)
  local lines={}
  for _,q in ipairs(sorted_keys(paid)) do
    local line={'[img=quality/'..q..'] '}
    for _,item in ipairs(sorted_keys(paid[q])) do
      line[#line+1]='[img=item/'..item..'] ×'..paid[q][item]..'  '
    end
    lines[#lines+1]=concat(line)
  end
  if #lines==0 then return {'ete.queue-no-new-parts'} end
  local text={}; for i,line in ipairs(lines) do if i>1 then text[#text+1]='\n  ' end; text[#text+1]=line end
  return concat(text)
end
local function message(entry,finished)
  local lines={ {'ete.install-summary',entry.ship,entry.count} }
  local keys=sorted_keys(entry.designs)
  for i=1,math.min(#keys,6) do
    local row=entry.designs[keys[i]]
    lines[#lines+1]='\n  '
    lines[#lines+1]={'ete.install-design-line',row.count,'[img=quality/'..row.quality..']',(prototypes.entity[row.name] and prototypes.entity[row.name].localised_name or row.name)}
  end
  if #keys>6 then lines[#lines+1]='\n  '; lines[#lines+1]={'ete.install-more-designs',#keys-6} end
  if next(entry.paid) then lines[#lines+1]='\n'; lines[#lines+1]={'ete.install-cost',item_cost(entry.paid)} end
  if finished then lines[#lines+1]='\n'; lines[#lines+1]={'ete.install-queue-empty'} end
  return concat(lines)
end
local function accumulate(entry,name,q,paid)
  entry.count=entry.count+1
  local key=name..':'..q
  local row=entry.designs[key] or {name=name,quality=q,count=0}; entry.designs[key]=row; row.count=row.count+1
  for _,stack in ipairs(paid or {}) do
    local quality=stack.quality or q
    entry.paid[quality]=entry.paid[quality] or {}
    local items=entry.paid[quality]; items[stack.name]=(items[stack.name] or 0)+stack.count
  end
end
local function fresh(ship,tick)
  return {ship=ship,count=0,designs={},paid={},since=tick}
end
function M.record(entity,paid,tick)
  local surface,force=entity.surface,entity.force
  local ship=surface.platform and surface.platform.name or surface.name
  local quality=entity.quality and entity.quality.name or 'normal'
  local key=surface.index..':'..force.index
  for _,player in pairs(force.connected_players or {}) do
    local mode=pref(player,'ete-install-notifications','batch')
    if mode~='none' then
      storage.ete_install_notices=storage.ete_install_notices or {}
      local by_player=storage.ete_install_notices[player.index] or {}; storage.ete_install_notices[player.index]=by_player
      local entry=by_player[key]
      if not entry or entry.mode~=mode then
        entry=fresh(ship,tick); entry.mode=mode; entry.force=force.index; entry.surface=surface.index; by_player[key]=entry
      end
      entry.ship=ship
      entry.idle_since=nil
      if mode=='individual' then
        local item=fresh(ship,tick); accumulate(item,entity.name,quality,paid); send(player,message(item,false),false)
      else
        accumulate(entry,entity.name,quality,paid)
      end
    end
  end
end
-- Completion means no valid queued requests remain, including paused ones.
-- Cancellations are not counted as installs; wording never claims they were paid.
function M.flush(tick,pending,valid_thruster,dirty)
  local notices=storage.ete_install_notices
  if not notices or not next(notices) then return end
  local due=dirty or tick%60==0
  if not due then
    for _,entries in pairs(notices) do for _,entry in pairs(entries) do
      if entry.mode=='batch' and entry.count>0 and tick-entry.since>=WINDOW then due=true; break end
    end if due then break end end
  end
  if not due then return end
  local remaining={}
  for _,request in pairs(pending or {}) do
    local e=request.entity
    if valid_thruster(e) then remaining[e.surface.index..':'..e.force.index]=true end
  end
  for _,index in ipairs(sorted_keys(notices)) do
    local player=game.get_player(index)
    local entries=notices[index]
    for _,key in ipairs(sorted_keys(entries)) do
      local entry=entries[key]
      if not player or not player.valid or not player.connected or player.force.index~=entry.force or pref(player,'ete-install-notifications','batch')~=entry.mode then
        entries[key]=nil
      else
        if remaining[key] then entry.idle_since=nil
        elseif not entry.idle_since then entry.idle_since=tick end
        local finished=entry.idle_since~=nil and tick-entry.idle_since>=QUIET
        if finished or (entry.mode=='batch' and entry.count>0 and tick-entry.since>=WINDOW) then
          if entry.count>0 then send(player,message(entry,finished),finished)
          elseif finished and entry.mode~='individual' then send(player,{'ete.install-empty-summary',entry.ship},true)
          elseif finished then send(player,{'ete.install-empty-summary',entry.ship},true) end
          if finished then entries[key]=nil else entry.count=0; entry.designs={}; entry.paid={}; entry.since=tick end
        end
      end
    end
    if not next(entries) then notices[index]=nil end
  end
end
function M.clear_surface(surface_index)
  for index,entries in pairs(storage.ete_install_notices or {}) do
    for key,entry in pairs(entries) do
      if entry.surface==surface_index then entries[key]=nil end
    end
    if not next(entries) then storage.ete_install_notices[index]=nil end
  end
end
return M
