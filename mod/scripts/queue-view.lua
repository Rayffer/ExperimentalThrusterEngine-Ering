-- Read-only platform construction dashboard and entity-bound waiting markers.
-- The installation queue in control.lua remains the single source of truth.
local M = {}
local deps
local PANEL = "ete-platform-construction"
local SPRITE = "ete-queue-waiting"
local colors = {muted={0.65,0.70,0.73}, blue={0.55,0.76,0.86}, amber={0.95,0.77,0.42},
  green={0.60,0.86,0.50}, red={1,0.42,0.35}}
function M.configure(helpers) deps=helpers end
local function active(entity)
  return deps.valid_thruster(entity) and not entity.to_be_deconstructed()
end

function M.clear_marker(unit)
  local marks=storage.ete_queue_markers
  local record=marks and marks[unit]
  if not record then return end
  if record.object and record.object.valid then record.object.destroy() end
  marks[unit]=nil
end
function M.mark(entity)
  if not active(entity) or not entity.unit_number or not entity.surface.platform then return end
  local unit=entity.unit_number
  storage.ete_queue_markers=storage.ete_queue_markers or {}
  local marks=storage.ete_queue_markers
  local old=marks[unit]
  if old and old.object and old.object.valid and old.force==entity.force.index then return end
  M.clear_marker(unit)
  -- Locate the marker inside the upper edge of the motor, away from its exhaust.
  local box=deps.safe_get(entity,"bounding_box")
  local y=box and box.left_top.y-entity.position.y+0.55 or -2
  local obj=rendering.draw_sprite{sprite=SPRITE,surface=entity.surface,
    target={entity=entity,offset={0,y}},x_scale=0.48,y_scale=0.48,
    forces={entity.force},render_layer="higher-selection-box",only_in_alt_mode=false}
  marks[unit]={object=obj,force=entity.force.index}
end
function M.sync_markers()
  local pending=storage.ete_pending_builds or {}
  for unit in pairs(storage.ete_queue_markers or {}) do
    local request=pending[unit]
    if not request or not active(request.entity) then M.clear_marker(unit) end
  end
  for _,request in pairs(pending) do M.mark(request.entity) end
end

local function sorted_values(map, compare)
  local values={}
  for _,v in pairs(map) do values[#values+1]=v end
  table.sort(values,compare)
  return values
end
local function quality_level(name)
  local q=prototypes.quality[name]
  return q and q.level or 0
end
local function row_less(a,b)
  local qa,qb=quality_level(a.quality),quality_level(b.quality)
  if qa~=qb then return qa<qb end
  if a.quality~=b.quality then return a.quality<b.quality end
  return a.name<b.name
end
local function add_demand(demand,name,quality)
  local key=name..":"..quality
  local line=demand[key]
  if not line then line={name=name,quality=quality,required=0};demand[key]=line end
  line.required=line.required+1
end
local function add_order(summary,entity,loadout,is_ghost)
  local quality=deps.thruster_quality(entity)
  local name=deps.variant_name(loadout.modules,loadout.promethium)
  if not prototypes.entity[name] then return end
  local key=name..":"..quality
  local group=summary.groups[key]
  if not group then
    group={name=name,quality=quality,built=0,ghosts=0,locked=0}
    summary.groups[key]=group
  end
  local locked=deps.research.missing_technology(entity.force,loadout.modules,loadout.promethium)
  if locked then group.locked=group.locked+1;summary.locked=summary.locked+1 end
  local retained={}
  if is_ghost then
    group.ghosts=group.ghosts+1;summary.ghosts=summary.ghosts+1
    add_demand(summary.demand,"thruster",quality)
  else
    group.built=group.built+1;summary.built=summary.built+1
    -- Keep parts already installed at the correct quality, exactly as Apply does.
    if deps.installed_quality(entity)==quality then
      local old=deps.paid_loadout(entity)
      for _,k in ipairs(old.modules) do retained[deps.component_items[k]]=true end
      if old.promethium then retained[deps.prom_item]=true end
    end
  end
  for _,k in ipairs(loadout.modules) do
    local item=deps.component_items[k]
    if not retained[item] then add_demand(summary.demand,item,quality) end
  end
  if loadout.promethium and not retained[deps.prom_item] then add_demand(summary.demand,deps.prom_item,quality) end
end
function M.summarise(hub)
  local summary={built=0,ghosts=0,locked=0,redo_blocked=0,groups={},demand={}}
  local redo={}
  local surface,force=hub.surface,hub.force
  for _,request in pairs(storage.ete_pending_builds or {}) do
    local e=request.entity
    if active(e) and e.surface.index==surface.index and e.force.index==force.index then
      add_order(summary,e,request,false)
      if not request.unpaid and e.name~=deps.variant_name(request.modules,request.promethium) then
        local user=deps.safe_get(e,"last_user")
        local index=deps.safe_get(user,"index") or 0
        if redo[index]==nil then redo[index]=deps.redo_pending and deps.redo_pending(user)==true or false end
        if redo[index] then summary.redo_blocked=summary.redo_blocked+1 end
      end
    end
  end
  -- Ghosts are queried only for a currently viewed hub, not every platform each tick.
  -- Ordinary vanilla ghosts and unrelated mod thrusters are not part of ETE.
  for _,g in ipairs(surface.find_entities_filtered{type="entity-ghost",ghost_type="thruster",force=force}) do
    if g.valid and g.type=="entity-ghost" and g.ghost_type=="thruster" and g.force.index==force.index then
      local name=g.ghost_name
      if name=="thruster" or string.find(name,"ete-thruster-",1,true)==1 then
        local loadout=deps.tagged_loadout(g.tags)
        if not loadout and name~="thruster" then
          local encoded=deps.get_loadout({name=name})
          if name==deps.variant_name(encoded.modules,encoded.promethium) then loadout=encoded end
        end
        if loadout then add_order(summary,g,loadout,true) end
      end
    end
  end
  local inv=deps.platform_inventory(hub)
  summary.inventory_available=inv~=nil
  summary.groups=sorted_values(summary.groups,row_less)
  summary.demand=sorted_values(summary.demand,row_less)
  local sig={tostring(summary.built),tostring(summary.ghosts),tostring(summary.locked),tostring(summary.redo_blocked),tostring(summary.inventory_available)}
  for _,g in ipairs(summary.groups) do
    sig[#sig+1]=table.concat({g.name,g.quality,g.built,g.ghosts,g.locked},":")
  end
  for _,d in ipairs(summary.demand) do
    d.stock=inv and inv.get_item_count{name=d.name,quality=d.quality} or nil
    d.missing=d.stock and math.max(0,d.required-d.stock) or nil
    sig[#sig+1]=table.concat({d.name,d.quality,d.required,tostring(d.stock)},":")
  end
  summary.signature=table.concat(sig,";")
  return summary
end
local function lab(parent,caption,width,color)
  local el=parent.add{type="label",caption=caption}
  if width then el.style.width=width;el.style.single_line=false;el.style.horizontally_squashable=true end
  if color then el.style.font_color=color end
  return el
end
local function sprite(parent,path,tooltip)
  local s=parent.add{type="sprite",sprite=path,resize_to_sprite=false,tooltip=tooltip}
  s.style.width=30;s.style.height=30
  return s
end
local function count_cell(parent,value,width,color)
  local el=lab(parent,tostring(value),width,color);el.style.horizontal_align="right"
end
function M.close(player)
  local relative=player.gui.relative
  local panel=relative and relative[PANEL]
  if panel and panel.valid then panel.destroy() end
end
local function valid_hub(player,hub)
  return hub and deps.safe_get(hub,"valid") and deps.safe_get(hub,"type")=="space-platform-hub"
    and hub.force.index==player.force.index and hub.surface.platform~=nil
end
function M.refresh(player,hub,cache)
  if not valid_hub(player,hub) then M.close(player);return end
  local relative=player.gui.relative
  if not relative then return end
  local key=tostring(hub.surface.index)..":"..hub.force.index
  local summary=cache and cache[key] or nil
  if not summary then summary=M.summarise(hub);if cache then cache[key]=summary end end
  if not deps.research.is_unlocked(player.force) and summary.built+summary.ghosts==0 then M.close(player);return end
  local panel=relative[PANEL]
  local ship=hub.surface.platform.name or hub.surface.name
  local signature="v2:"..key..":"..ship..":"..summary.signature
  if panel and panel.valid and panel.tags.signature==signature then return end
  if not (panel and panel.valid) then
    panel=relative.add{type="frame",name=PANEL,direction="vertical",caption={"ete.queue-panel-title"},
      anchor={gui=defines.relative_gui_type.space_platform_hub_gui,position=defines.relative_gui_position.right}}
    panel.style.width=345
    panel.style.padding=8
  else panel.clear() end
  panel.tags={signature=signature}
  local body=panel.add{type="flow",direction="vertical"}
  body.style.vertical_spacing=4
  lab(body,ship,315,colors.blue)
  local total=summary.built+summary.ghosts
  lab(body,{"ete.queue-panel-total",total},315,total==0 and colors.green or colors.amber)
  lab(body,{"ete.queue-panel-builtin",summary.built},315,colors.muted)
  lab(body,{"ete.queue-panel-ghosts",summary.ghosts},315,colors.muted)
  if total==0 then lab(body,{"ete.queue-panel-empty"},315,colors.green);return end
  if summary.locked>0 then lab(body,{"ete.queue-panel-locked",summary.locked},315,colors.red) end
  if summary.redo_blocked>0 then lab(body,{"ete.queue-panel-redo-blocked",summary.redo_blocked},315,colors.amber) end
  local scroll=body.add{type="scroll-pane",direction="vertical",horizontal_scroll_policy="never",vertical_scroll_policy="auto"}
  scroll.style.maximal_height=415;scroll.style.width=325
  local content=scroll.add{type="flow",direction="vertical"}
  content.style.vertical_spacing=5
  lab(content,{"ete.queue-panel-designs"},300,colors.blue)
  for _,g in ipairs(summary.groups) do
    local row=content.add{type="flow",direction="horizontal"};row.style.vertical_align="center";row.style.horizontal_spacing=5
    local icon=sprite(row,"item/"..g.name,prototypes.entity[g.name].localised_name)
    local desc=row.add{type="flow",direction="vertical"};desc.style.vertical_spacing=0
    lab(desc,prototypes.entity[g.name].localised_name,202,g.name:find("-promethium",1,true) and {0.91,0.35,0.44} or colors.blue)
    lab(desc,{"",deps.quality_caption(g.quality)," · ",{"ete.queue-panel-split",g.built,g.ghosts}},202,colors.muted)
    count_cell(row,"×"..(g.built+g.ghosts),36,colors.amber)
  end
  content.add{type="line"}
  lab(content,{"ete.queue-panel-materials"},300,colors.blue)
  if not summary.inventory_available then lab(content,{"ete.no-platform-inventory"},300,colors.red) end
  local t=content.add{type="table",column_count=4}
  t.style.horizontal_spacing=5;t.style.vertical_spacing=3
  lab(t,{"ete.queue-panel-item"},150,colors.muted)
  lab(t,{"ete.queue-panel-needed"},45,colors.muted)
  lab(t,{"ete.queue-panel-stock"},43,colors.muted)
  lab(t,{"ete.queue-panel-missing"},48,colors.muted)
  for _,d in ipairs(summary.demand) do
    local cell=t.add{type="flow",direction="horizontal"};cell.style.width=150;cell.style.vertical_align="center";cell.style.horizontal_spacing=4
    -- The vanilla thruster item uses the entity's translated name, not item-name.thruster.
    local item_name=d.name=="thruster" and prototypes.entity["thruster"].localised_name or {"item-name."..d.name}
    sprite(cell,"item/"..d.name,{"",item_name," · ",deps.quality_caption(d.quality)})
    local words=cell.add{type="flow",direction="vertical"};words.style.vertical_spacing=0
    lab(words,item_name,114)
    lab(words,deps.quality_caption(d.quality),114,colors.muted)
    count_cell(t,d.required,45)
    count_cell(t,d.stock or "—",43,colors.muted)
    count_cell(t,d.missing or "—",48,d.missing and d.missing>0 and colors.red or colors.green)
  end
  local legend=body.add{type="flow",direction="horizontal"};legend.style.vertical_align="center"
  sprite(legend,SPRITE)
  lab(legend,{"ete.queue-panel-legend"},270,colors.muted)
end
function M.refresh_all()
  local cache={}
  for _,player in pairs(game.connected_players) do
    M.refresh(player,deps.safe_get(player,"opened"),cache)
  end
end
function M.on_opened(event)
  local player=game.get_player(event.player_index)
  if player then M.refresh(player,event.entity) end
end
return M
