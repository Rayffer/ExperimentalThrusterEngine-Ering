local performance = require("shared.performance")
local curve = require("shared.performance-curve")
local research = require("shared.research")
local discovery = require("shared.discovery")
local visibility = require("scripts.design-visibility")
local pipette = require("scripts.pipette")
local catalog_gui = require("shared.catalog-gui")
local analysis = require("scripts.performance-simulator")
local analysis_graph = require("scripts.analysis-graph")
local thruster_array = require("shared.thruster-array")
local queue_view = require("scripts.queue-view")
local history = require("scripts.construction-history")
local install_notices = require("scripts.install-notifications")
local lifecycle = require("scripts.lifecycle")
local loadout_ids = require("shared.loadout")
local GUI_NAME = "ete-thruster-engineering"
local PICKER_NAME = "ete-component-picker"
local BENCH_WIDTH = 610
local PICKER_WIDTH = 54
local COMPONENTS = loadout_ids.components
local COMPONENT_ITEMS = loadout_ids.component_items
local PROM_ITEM = loadout_ids.prom_item
local sorted_modules = loadout_ids.sorted_modules
local copy_modules = loadout_ids.copy_modules
local variant_name = loadout_ids.variant_name
local get_loadout = loadout_ids.get_loadout
local component_key_from_item = loadout_ids.component_key_from_item
local function entity_prototype_exists(name) return prototypes.entity[name] ~= nil end
local function tagged_loadout(tags) return loadout_ids.tagged_loadout(tags, entity_prototype_exists) end

local function valid_thruster(entity)
  return entity and entity.valid and entity.type == "thruster"
    and (entity.name == "thruster" or string.find(entity.name,"ete-thruster-",1,true)==1)
end

local function pending_for(entity)
  return entity and entity.valid and entity.unit_number and storage.ete_pending_builds and storage.ete_pending_builds[entity.unit_number]
end


-- An unpaid configured rebuild retains its native identity while disabled.
local function unpaid_for(entity)
  local request=pending_for(entity)
  return request and request.unpaid==true
end
local function paid_loadout(entity)
  if unpaid_for(entity) then return {modules={},promethium=false} end
  return get_loadout(entity)
end

-- LuaObjects throw when an unavailable property/method is indexed. Keep optional
-- API members behind protected access so a prototype variation cannot crash Apply.
local function safe_get(object, key)
  if not object then return nil end
  local ok, value = pcall(function() return object[key] end)
  if ok then return value end
  return nil
end

local function safe_call(object, method, ...)
  local fn = safe_get(object, method)
  if type(fn) ~= "function" then return false, nil end
  return pcall(fn, ...)
end

-- One component quality per installed loadout. Older releases always paid
-- normal-quality components, even in legendary thrusters. Do not promote them.
local function thruster_quality(entity)
  local quality = safe_get(entity, "quality")
  return safe_get(quality, "name") or "normal"
end
local function installed_quality(entity)
  local record = storage.ete_loadouts and storage.ete_loadouts[entity.unit_number]
  return record and record.component_quality or "normal"
end
local function quality_caption(quality)
  return {"", "[img=quality/"..quality.."] ", {"quality-name."..quality}}
end
-- Suppress our mining refund only during our own paid native fast-replace.
-- The transaction in apply_configuration already accounts for all parts.
local replacing_unit
local replacing_with_history
local function replace_thruster(entity, modules, promethium, track_history)
  if not valid_thruster(entity) then return nil end
  local name = variant_name(modules, promethium)
  if not prototypes.entity[name] then return nil end
  if entity.name == name then return entity end
  local surface, position, direction, force = entity.surface, entity.position, entity.direction, entity.force
  local old_name, old_unit = entity.name, entity.unit_number
  local history_player = safe_get(entity, "last_user")
  local quality = thruster_quality(entity)
  local health, color = safe_get(entity, "health"), safe_get(entity, "color")
  local args={name=name,position=position,direction=direction,force=force}
  local checked, allowed=safe_call(surface,"can_fast_replace",args)
  if not checked or not allowed then
    history.replace_failed(old_name,name,old_unit,"can_fast_replace rejected")
    return nil
  end
  args.quality=quality
  args.fast_replace=true
  args.spill=false
  args.raise_built=false
  args.create_build_effect_smoke=false
  -- Only attach a native action to a verified existing construction group.
  local plan=track_history and history.prepare_swap(entity,history_player) or nil
  if plan then args.player=history_player; args.undo_index=plan.index end
  replacing_unit=old_unit
  replacing_with_history=plan~=nil
  local ok,replacement=safe_call(surface,"create_entity",args)
  replacing_unit=nil
  replacing_with_history=nil
  if not ok or not valid_thruster(replacement) or replacement.name~=name then
    history.replace_failed(old_name,name,old_unit,"create_entity failed; original valid="..tostring(entity.valid))
    return nil
  end
  if entity.valid and entity~=replacement then
    -- Defensive: no independent second motor may be introduced by ETE.
    replacement.destroy()
    history.replace_failed(old_name,name,old_unit,"original still exists")
    return nil
  end
  -- Native fast-replace manages fluid transfer. Do not insert the old fluid
  -- a second time, which could duplicate propellant into a connected segment.
  local new_health=safe_get(replacement,"health")
  if type(health)=="number" and type(new_health)=="number" then
    pcall(function() replacement.health=math.min(health,new_health) end)
  end
  if color then pcall(function() replacement.color=color end) end
  if history_player then pcall(function() replacement.last_user=history_player end) end
  storage.ete_loadouts=storage.ete_loadouts or {}
  if old_unit then storage.ete_loadouts[old_unit]=nil end
  lifecycle.track(replacement)
  storage.ete_loadouts[replacement.unit_number]={modules=copy_modules(modules),promethium=promethium,component_quality=quality}
  history.finish_swap(plan,replacement)
  history.swap(surface,position,old_name,old_unit,replacement,history_player,plan and "fast_replace_history" or "fast_replace")
  return replacement
end

local function close_component_picker(player)
  local picker=player.gui.screen[PICKER_NAME]
  if picker and picker.valid then picker.destroy() end
end

local function destroy_gui(player)
  if storage.ete_confirm_ticks then storage.ete_confirm_ticks[player.index]=nil end
  close_component_picker(player)
  local frame = player.gui.screen[GUI_NAME]
  if frame and frame.valid then frame.destroy() end
  if storage.ete_open_entities then storage.ete_open_entities[player.index]=nil end
end


-- player.surface is the viewed surface, not physical_surface (remote view).
local function same_viewed_surface(player,entity)
  local viewed=safe_get(player,"surface")
  return valid_thruster(entity) and viewed and viewed.index==entity.surface.index
end

local function platform_inventory(entity)
  local surface = safe_get(entity, "surface")
  local platform = safe_get(surface, "platform")
  local hub = safe_get(platform, "hub")
  if not hub or not safe_get(hub, "valid") then return nil end
  local ok, inventory = safe_call(hub, "get_inventory", defines.inventory.hub_main)
  if ok and inventory and safe_get(inventory, "valid") then return inventory end
  return nil
end

-- Lists all deficits in deterministic slot order, not just the first.
local function missing_parts(inv, entity, modules, promethium, count_item)
  count_item = count_item or function(item, quality) return inv.get_item_count{name=item, quality=quality} end
  local old = paid_loadout(entity)
  local quality = thruster_quality(entity)
  local same_quality = installed_quality(entity) == quality
  local installed, missing = {}, {}
  if same_quality then
    for _, key in ipairs(old.modules) do installed[key] = true end
  end
  for _, key in ipairs(modules) do
    local item = COMPONENT_ITEMS[key]
    if not installed[key] and count_item(item, quality) < 1 then
      missing[#missing+1] = item
    end
  end
  if promethium and not (same_quality and old.promethium) and count_item(PROM_ITEM, quality) < 1 then
    missing[#missing+1] = PROM_ITEM
  end
  return missing
end

local function research_required(technology)
  return {"ete.component-research-required", {"technology-name."..technology}}
end

local function report_missing(player, missing, quality)
  if not player or #missing == 0 then return end
  local list = {""}
  for _, item in ipairs(missing) do
    list[#list+1] = {"ete.missing-list-line", "[item="..item.."]", {"item-name."..item}}
  end
  player.print({"ete.missing-quality-list", quality_caption(quality), list})
end

-- A discovery belongs to the force and survives removal of the last instance.
local function discover(entity, player)
  if unpaid_for(entity) then return end
  local loadout = get_loadout(entity)
  if entity.name == "thruster" or entity.name ~= variant_name(loadout.modules, loadout.promethium) then return end
  storage.ete_discovered = storage.ete_discovered or {}
  local force = entity.force
  local newly_discovered=discovery.record(storage.ete_discovered,force.index,entity.name,loadout)
  if not newly_discovered then return end
  if not storage.ete_importing_discoveries then visibility.sync_design(force,storage.ete_discovered,entity.name) end
  -- A successful paid installation is shared by the entire force, including automation.
  if player or not storage.ete_importing_discoveries then
    -- Automatic discoveries must not bypass the install sound preference.
    if player then
      force.print({"ete.design-discovered", prototypes.entity[entity.name].localised_name})
    else
      force.print({"ete.design-discovered", prototypes.entity[entity.name].localised_name},{sound=defines.print_sound.never})
    end
  end
end

local function clear_pending(unit)
  if unit then queue_view.clear_marker(unit) end
  if unit and storage.ete_pending_builds and storage.ete_pending_builds[unit] then
    storage.ete_pending_builds[unit] = nil
    storage.ete_queue_dirty=true
  end
  if unit and not (storage.ete_loadouts and storage.ete_loadouts[unit]) then lifecycle.forget(unit) end
end

-- Presentation-only helpers.
local COLORS = {
  muted={0.65,0.70,0.73}, green={0.60,0.86,0.50}, red={1,0.42,0.35},
  amber={0.95,0.77,0.42}, blue={0.55,0.76,0.86},
  vulcanus={0.93,0.61,0.28}, fulgora={0.85,0.55,0.80},
  gleba={0.62,0.79,0.40}, aquilo={0.44,0.80,0.93}, promethium={0.91,0.35,0.44}
}
local SLOT_NAMES = {"ete-slot-one", "ete-slot-two", "ete-promethium-slot"}
local function find_child(parent, name)
  if not parent or not parent.valid then return nil end
  for _, child in pairs(parent.children) do
    if child.valid and child.name == name then return child end
    local nested = find_child(child, name)
    if nested then return nested end
  end
  return nil
end
local function slot_item(slot)
  return slot and slot.tags and slot.tags.item or nil
end
local function selected_module(frame, slot_name)
  return component_key_from_item(slot_item(find_child(frame, slot_name)))
end
local function label(parent, name, caption, width, color)
  local el = parent.add{type="label", name=name, caption=caption}
  if width then
    el.style.single_line = false
    el.style.maximal_width = width
    el.style.horizontally_squashable = true
  end
  if color then el.style.font_color = color end
  return el
end
local function planet_for_item(item)
  if item == PROM_ITEM then return "promethium" end
  local key = component_key_from_item(item)
  return key and string.match(key, "^[^-]+") or "empty"
end
local function make_component_slot(parent, name, caption, elem_value, allowed_items, quality, box_height)
  local card = parent.add{type="frame", name=name.."-frame", direction="vertical", style="inside_shallow_frame"}
  card.style.padding = 5
  card.style.margin = 0
  card.style.horizontally_stretchable = false
  card.style.vertically_stretchable = false
  card.style.width = 166
  card.style.height = box_height or 144
  -- Keep the full-height core card, centering its contents as a group.
  card.style.vertical_align = (box_height and box_height > 200) and "center" or "top"
  local title = label(card, name.."-title", caption, 150, COLORS.blue)
  title.style.minimal_height = 32
  local row = card.add{type="flow", direction="horizontal"}
  row.style.vertical_align = "top"
  row.style.horizontal_spacing = 6
  local slot = row.add{type="sprite-button", name=name, sprite=elem_value and "item/"..elem_value or nil,
    quality=quality, tags={ete_fixed_slot=true,item=elem_value}, style="slot_button",
    tooltip={"ete.component-picker-tooltip",quality_caption(quality)},mouse_button_filter={"left", "right"}}
  slot.style.width=40; slot.style.height=40
  local status = row.add{type="flow", direction="vertical"}
  status.style.vertical_spacing=0
  label(status,name.."-status",{"ete.bench-empty"},102,COLORS.muted)
  label(status,name.."-stock","",102,COLORS.muted)
  local detail = label(card,name.."-detail",{"ete.bench-select"},150,COLORS.muted)
  detail.style.minimal_height=28
  return card
end
local METRICS = {
  {key="thrust",caption="ete.metric-thrust",tooltip="ete.metric-thrust-tip",lower=false},
  {key="volume",caption="ete.metric-volume",tooltip="ete.metric-volume-tip",lower=true,threshold=true},
  {key="usage",caption="ete.metric-usage",tooltip="ete.metric-usage-tip",lower=true},
  {key="efficiency",caption="ete.metric-effectivity",tooltip="ete.metric-effectivity-tip",lower=false},
  {key="min_thrust",caption="ete.metric-min-thrust",tooltip="ete.metric-min-thrust-tip",lower=false},
  {key="min_volume",caption="ete.metric-min-volume",tooltip="ete.metric-min-volume-tip",lower=true,threshold=true},
  {key="min_usage",caption="ete.metric-min-usage",tooltip="ete.metric-min-usage-tip",lower=true},
  {key="min_efficiency",caption="ete.metric-min-effectivity",tooltip="ete.metric-min-effectivity-tip",lower=false}
}
local read_performance = curve.endpoint_stats
local function synergy_caption(modules,prom)
  local sy=performance.synergy(modules)
  if not sy then return {prom and "ete.synergy-core-only" or "ete.synergy-none"} end
  return {"ete.synergy-summary",{"ete.synergy-"..sy.id},prom and 3 or 1}
end
local function make_synergy_panel(parent)
  local panel=parent.add{type="frame",name="ete-synergy-panel",direction="vertical",style="inside_shallow_frame"}
  panel.style.padding=7; panel.style.horizontally_stretchable=true
  label(panel,nil,{"ete.synergy-heading"},550,COLORS.blue)
  label(panel,"ete-synergy-installed","",550,COLORS.muted)
  label(panel,"ete-synergy-target","",550,COLORS.muted)
  label(panel,"ete-synergy-detail","",550,COLORS.muted)
end
local function fixed_label(parent,name,caption,width,color)
  local el=label(parent,name,caption,width,color)
  el.style.width=width
  return el
end
local function make_diagnostics(parent)
  local panel=parent.add{type="frame",name="ete-diagnostics",direction="vertical",style="inside_shallow_frame"}
  panel.style.padding=8
  panel.style.horizontally_stretchable=true
  label(panel,nil,{"ete.bench-diagnostics"},nil,COLORS.blue)
  local t=panel.add{type="table",column_count=5}
  t.style.horizontal_spacing=8; t.style.vertical_spacing=4
  for _,h in ipairs({{"ete.metric",155},{"ete.current",77},{"ete.proposed",82},{"ete.delta",76},{"ete.relative",105}}) do
    fixed_label(t,nil,{h[1]},h[2],COLORS.muted)
  end
  for _,m in ipairs(METRICS) do
    fixed_label(t,nil,{m.caption},155).tooltip={m.tooltip}
    fixed_label(t,"ete-current-"..m.key,"",77)
    fixed_label(t,"ete-proposed-"..m.key,"",82)
    fixed_label(t,"ete-delta-"..m.key,"",76)
    local bar=t.add{type="progressbar",name="ete-bar-"..m.key,value=0,tooltip={m.threshold and "ete.bar-volume-tip" or "ete.bar-tip"}}
    bar.style.width=105; bar.style.bar_width=10
    bar.style.color=COLORS.blue
  end
  label(panel,nil,{"ete.metrics-note"},550,COLORS.muted)
end
-- Screen-space side palette: independent of the bench layout, so opening it never
-- changes the size or position of the schematic. GuiLocation is in screen pixels.
local function position_component_picker(player, frame, picker)
  local scale=player.display_scale or 1
  local resolution=player.display_resolution or {width=1920,height=1080}
  local loc=frame.location
  local bench_width=math.ceil(BENCH_WIDTH*scale)
  local x=loc and (loc.x or loc[1]) or (resolution.width-bench_width)/2
  local y=loc and (loc.y or loc[2]) or 0
  local slot=picker.tags.slot
  local core=slot==SLOT_NAMES[3]
  local height=math.ceil((core and 96 or 228)*scale)
  local width=math.ceil(PICKER_WIDTH*scale)
  local gap=math.ceil(6*scale)
  local left=x-width-gap
  local right=x+bench_width+gap
  local px=core and right or left
  -- Prefer the corresponding side, but keep the palette on-screen if the
  -- display is narrow or the bench is near an edge.
  if px<0 or px+width>resolution.width then
    local other=core and left or right
    if other>=0 and other+width<=resolution.width then px=other end
  end
  local offset=core and 196 or slot==SLOT_NAMES[2] and 216 or 102
  local py=y+offset*scale
  px=math.floor(math.max(0,math.min(px,math.max(0,resolution.width-width))))
  py=math.floor(math.max(0,math.min(py,math.max(0,resolution.height-height))))
  local old=picker.location
  if not old or (old.x or old[1])~=px or (old.y or old[2])~=py then picker.location={x=px,y=py} end
end

local function refresh_gui(player)
  local frame=player.gui.screen[GUI_NAME]
  if not (frame and frame.valid) then return end
  if not research.is_unlocked(player.force) then destroy_gui(player); return end
  local entity=storage.ete_open_entities and storage.ete_open_entities[player.index]
  if not same_viewed_surface(player,entity) then destroy_gui(player); return end
  -- Same-version development saves may contain the retired simulator.
  local retired=frame["ete-performance-simulator"]
  if retired and retired.valid then
    retired.destroy()
    local content=frame["ete-bench-content"];if content and content.valid then content.visible=true end
    if storage.ete_confirm_ticks then storage.ete_confirm_ticks[player.index]=nil end
  end
  local old_button=find_child(frame,"ete-sim-open");if old_button and old_button.valid then old_button.destroy() end
  local diagram=find_child(frame,"ete-diagram")
  -- Old GUI may survive a mod update in an existing save.
  if not diagram or not find_child(frame,"ete-bar-min_efficiency") or not find_child(frame,"ete-synergy-target") then destroy_gui(player); return end
  local old=get_loadout(entity)
  local required_quality=thruster_quality(entity)
  local paid_quality=installed_quality(entity)
  local legacy_mismatch=paid_quality~=required_quality and (#old.modules>0 or old.promethium)
  local quality_note=find_child(frame,"ete-required-quality")
  if not quality_note or not frame.tags.ete_side_picker then destroy_gui(player); return end
  quality_note.caption=legacy_mismatch and {"ete.legacy-quality", quality_caption(paid_quality), quality_caption(required_quality)} or {"ete.required-quality", quality_caption(required_quality)}
  quality_note.style.font_color=legacy_mismatch and COLORS.amber or COLORS.muted
  local installed={}
  for _,k in ipairs(old.modules) do installed[COMPONENT_ITEMS[k]]=true end
  if old.promethium then installed[PROM_ITEM]=true end
  local inv=platform_inventory(entity)
  local selected={}
  local counts={}
  local function count(item)
    if not inv then return 0 end
    if counts[item]==nil then counts[item]=inv.get_item_count{name=item,quality=required_quality} end
    return counts[item]
  end
  local missing=false
  for _,name in ipairs(SLOT_NAMES) do
    local slot=find_child(frame,name)
    local item=slot_item(slot)
    slot.sprite=item and "item/"..item or ""
    slot.quality=required_quality
    local status=find_child(frame,name.."-status")
    local stock=find_child(frame,name.."-stock")
    local detail=find_child(frame,name.."-detail")
    local title=find_child(frame,name.."-title")
    local planet=planet_for_item(item)
    title.style.font_color=COLORS[planet] or COLORS.muted
    local core_locked=name==SLOT_NAMES[3] and not research.item_unlocked(player.force,PROM_ITEM)
    slot.enabled=not core_locked
    slot.tooltip=core_locked and research_required(research.core_technology) or {"ete.component-picker-tooltip",quality_caption(required_quality)}
    if core_locked and not item then
      title.style.font_color=COLORS.muted
      status.caption={"ete.component-locked"}; status.style.font_color=COLORS.muted
      stock.caption=""; detail.caption=research_required(research.core_technology); detail.tooltip=slot.tooltip
    elseif not item then
      status.caption={"ete.bench-empty"}; status.style.font_color=COLORS.muted
      stock.caption=""; detail.caption={"ete.bench-select"}; detail.tooltip=nil
    else
      selected[item]=true
      local n=count(item)
      stock.caption=inv and {"ete.bench-stock",n} or {"ete.bench-stock-unknown"}
      detail.caption={"item-name."..item}; detail.tooltip={"item-description."..item}
      if installed[item] and not legacy_mismatch then status.caption={"ete.bench-installed"}; status.style.font_color=COLORS.green
      elseif n>0 then status.caption={"ete.bench-ready"}; status.style.font_color=COLORS.amber
      else status.caption={"ete.bench-missing"}; status.style.font_color=COLORS.red; missing=true end
    end
  end
  local a=slot_item(find_child(frame,SLOT_NAMES[1]))
  local b=slot_item(find_child(frame,SLOT_NAMES[2]))
  local prom=slot_item(find_child(frame,SLOT_NAMES[3]))==PROM_ITEM
  local duplicate=a and a==b
  local beta_planet = duplicate and "empty" or planet_for_item(b)
  diagram.sprite="ete-schematic-"..planet_for_item(a).."-"..beta_planet.."-"..(prom and "on" or "off")
  local modules=sorted_modules(component_key_from_item(a),component_key_from_item(b))
  local old_synergy=performance.synergy(old.modules)
  local new_synergy=performance.synergy(modules)
  local unknown=new_synergy and not discovery.known(storage.ete_discovered,player.force.index,variant_name(modules,prom))
  local installed_synergy=find_child(frame,"ete-synergy-installed")
  installed_synergy.caption={"ete.synergy-installed",synergy_caption(old.modules,old.promethium)}
  installed_synergy.style.font_color=old_synergy and COLORS.green or COLORS.muted
  local target_synergy=find_child(frame,"ete-synergy-target")
  target_synergy.caption={"ete.synergy-target",unknown and {"ete.synergy-undiscovered"} or synergy_caption(modules,prom)}
  target_synergy.style.font_color=unknown and COLORS.amber or new_synergy and (prom and COLORS.promethium or COLORS.green) or COLORS.muted
  local synergy_detail=find_child(frame,"ete-synergy-detail")
  synergy_detail.caption=unknown and {"ete.synergy-undiscovered-hint"} or new_synergy and {"ete.synergy-"..new_synergy.id..(prom and "-amplified" or "-effect")} or {prom and "ete.synergy-direct-only" or "ete.synergy-instruction"}
  local vanilla=prototypes.entity["thruster"]
  local reference=curve.reference_curve(vanilla)
  local quality=safe_get(entity,"quality")
  local level=safe_get(quality,"level")
  local quality_factor=curve.quality_factor(level)
  local reference_stats=read_performance(vanilla,{},false,reference,quality_factor)
  local current=read_performance(safe_get(entity,"prototype"),old.modules,old.promethium,reference,quality_factor)
  local proposed=read_performance(prototypes.entity[variant_name(modules,prom)],modules,prom,reference,quality_factor)
  for _,m in ipairs(METRICS) do
    local c,p=current[m.key],proposed[m.key]
    local is_threshold=m.threshold
    local is_thrust=m.key=="thrust" or m.key=="min_thrust"
    local delta=is_threshold and (p-c)*100 or (p/c-1)*100
    local color=COLORS.muted
    if math.abs(delta)>0.005 then
      if m.lower==nil then color=COLORS.blue
      elseif (m.lower and delta<0) or (not m.lower and delta>0) then color=COLORS.green
      else color=COLORS.red end
    else delta=0 end
    local format=is_threshold and "%.1f%%" or is_thrust and "%.2f GN" or "%.3fx"
    local display_scale=is_threshold and 100 or 1
    find_child(frame,"ete-current-"..m.key).caption=string.format(format,c*display_scale)
    find_child(frame,"ete-proposed-"..m.key).caption=string.format(format,p*display_scale)
    local d=find_child(frame,"ete-delta-"..m.key)
    d.caption=string.format(is_threshold and "%+.1f pp" or "%+.1f%%",delta); d.style.font_color=color
    local bar=find_child(frame,"ete-bar-"..m.key)
    local relative=p/reference_stats[m.key]
    bar.value=math.min(1,math.max(0,relative/4)); bar.style.color=color==COLORS.muted and COLORS.blue or color
    if unknown then
      find_child(frame,"ete-proposed-"..m.key).caption="???"
      d.caption="—"; d.style.font_color=COLORS.muted
      bar.value=0
    end
  end
  for _,item in ipairs({COMPONENT_ITEMS[COMPONENTS[1]],COMPONENT_ITEMS[COMPONENTS[2]],COMPONENT_ITEMS[COMPONENTS[3]],COMPONENT_ITEMS[COMPONENTS[4]],PROM_ITEM}) do
    local el=find_child(frame,"ete-hub-"..item)
    el.caption=inv and tostring(count(item)) or "—"
    el.style.font_color=inv and count(item)>0 and COLORS.green or COLORS.muted
  end
  local picker=player.gui.screen[PICKER_NAME]
  if picker and picker.valid then
    position_component_picker(player,frame,picker)
    local column=find_child(picker,"ete-picker-column")
    if column then
      for _,button in pairs(column.children) do
        local item=button.tags.item
        if item then button.number=count(item); button.quality=required_quality end
      end
    end
  end
  local changed=legacy_mismatch
  for item in pairs(installed) do if not selected[item] then changed=true end end
  for item in pairs(selected) do if not installed[item] then changed=true end end
  local locked_tech=research.missing_technology(player.force,modules,prom)
  local stock=find_child(frame,"ete-inventory-status")
  stock.caption=locked_tech and research_required(locked_tech) or not inv and {"ete.no-platform-inventory"} or missing and {"ete.bench-missing-parts"} or changed and {"ete.bench-ready-to-apply"} or {"ete.bench-synced"}
  stock.style.font_color=(locked_tech or not inv or missing) and COLORS.red or changed and COLORS.amber or COLORS.green
  find_child(frame,"ete-apply").enabled=not locked_tech and inv~=nil and not missing and not duplicate and changed
  find_child(frame,"ete-remove").enabled=inv~=nil and next(installed)~=nil
end
local function open_gui(player, entity)
  if not valid_thruster(entity) then player.print({"ete.select-thruster"}); return end
  if unpaid_for(entity) then destroy_gui(player); player.print({"ete.unpaid-waiting"}); return end
  if not research.is_unlocked(player.force) then
    destroy_gui(player)
    player.print({"ete.bench-research-required"})
    return
  end
  destroy_gui(player)
  local loadout=get_loadout(entity)
  local module_items={}
  for _,key in ipairs(COMPONENTS) do module_items[#module_items+1]=COMPONENT_ITEMS[key] end
  local first=loadout.modules[1] and COMPONENT_ITEMS[loadout.modules[1]] or nil
  local second=loadout.modules[2] and COMPONENT_ITEMS[loadout.modules[2]] or nil
  local frame=player.gui.screen.add{type="frame",name=GUI_NAME,direction="vertical",caption={"ete.gui-title"},tags={ete_side_picker=true}}
  frame.auto_center=true; frame.style.width=BENCH_WIDTH; frame.style.padding=10
  -- Spacing belongs to a vertical flow, not a FrameStyle.
  local content=frame.add{type="flow",name="ete-bench-content",direction="vertical"}
  content.style.vertical_spacing=8
  content.style.horizontally_stretchable=true
  label(content,nil,{"ete.bench-heading"},570,COLORS.muted)
  label(content,"ete-required-quality",{"ete.required-quality",quality_caption(thruster_quality(entity))},570,COLORS.muted)
  local schematic=content.add{type="flow",name="ete-schematic",direction="horizontal"}
  schematic.style.horizontally_stretchable=true; schematic.style.horizontal_align="center"
  schematic.style.horizontal_spacing=12; schematic.style.vertical_align="top"
  local left=schematic.add{type="flow",direction="vertical"}
  left.style.vertical_spacing=8; left.style.width=166; left.style.height=296
  left.style.horizontal_align="center"; left.style.vertical_align="top"
  left.style.margin=0; left.style.padding=0; left.style.horizontally_stretchable=false
  make_component_slot(left,SLOT_NAMES[1],{"ete.slot-one"},first,module_items,thruster_quality(entity))
  make_component_slot(left,SLOT_NAMES[2],{"ete.slot-two"},second,module_items,thruster_quality(entity))
  local diagram=schematic.add{type="sprite",name="ete-diagram",sprite="ete-schematic-empty-empty-off",tooltip={"ete.thruster-ghost"},resize_to_sprite=true}
  diagram.style.width=226; diagram.style.height=296
  diagram.style.margin=0; diagram.style.horizontally_stretchable=false
  diagram.style.top_margin=0
  diagram.style.bottom_margin=0
  local right=schematic.add{type="flow",direction="vertical"}
  right.style.width=166; right.style.height=296; right.style.horizontal_align="center"
  right.style.vertical_align="top"; right.style.margin=0; right.style.padding=0
  right.style.horizontally_stretchable=false
  make_component_slot(right,SLOT_NAMES[3],{"ete.promethium-slot"},loadout.promethium and PROM_ITEM or nil,{PROM_ITEM},thruster_quality(entity),296)
  make_synergy_panel(content)
  make_diagnostics(content)
  local hub=content.add{type="frame",direction="vertical",style="inside_shallow_frame"}
  hub.style.padding=7; hub.style.horizontally_stretchable=true
  label(hub,nil,{"ete.bench-hub"},nil,COLORS.blue)
  local parts=hub.add{type="flow",direction="horizontal"}; parts.style.horizontal_spacing=12; parts.style.horizontal_align="center"; parts.style.horizontally_stretchable=true
  local all={}; for _,item in ipairs(module_items) do all[#all+1]=item end; all[#all+1]=PROM_ITEM
  for _,item in ipairs(all) do
    local col=parts.add{type="flow",direction="vertical"}; col.style.horizontal_align="center"; col.style.width=90; col.style.vertical_spacing=2
    local icon=col.add{type="sprite-button",sprite="item/"..item,quality=thruster_quality(entity),tooltip={"",{"item-name."..item}," · ",quality_caption(thruster_quality(entity))},style="slot_button"}; icon.style.width=36; icon.style.height=36
    label(col,"ete-hub-"..item,"—",80,COLORS.muted)
  end
  label(hub,"ete-inventory-status","",550,COLORS.muted)
  local pending = pending_for(entity)
  if pending then
    local target = prototypes.entity[variant_name(pending.modules, pending.promethium)]
    label(hub,"ete-pending-note",{"ete.pending-note", target and target.localised_name or "?"},550,COLORS.amber)
    hub.add{type="button",name="ete-cancel-pending",caption={"ete.pending-cancel"}}
  end
  local buttons=content.add{type="flow",direction="horizontal"}; buttons.style.horizontally_stretchable=true; buttons.style.horizontal_align="center"; buttons.style.horizontal_spacing=6
  buttons.add{type="button",name="ete-apply",caption={"ete.apply"},style="confirm_button"}
  buttons.add{type="button",name="ete-remove",caption={"ete.remove-all"}}
  buttons.add{type="button",name="ete-close",caption={"ete.close"}}
  storage.ete_open_entities=storage.ete_open_entities or {}
  storage.ete_open_entities[player.index]=entity
  refresh_gui(player)
  pcall(function() player.opened=frame end)
end

-- Fixed-quality component picker: only item identities can be selected.
local function select_component(player, slot_name, item)
  local frame=player.gui.screen[GUI_NAME]
  local entity=storage.ete_open_entities and storage.ete_open_entities[player.index]
  if not (frame and frame.valid and same_viewed_surface(player,entity)) then destroy_gui(player); return end
  local slot=find_child(frame,slot_name)
  if not slot or not slot.tags.ete_fixed_slot then return end
  if slot_name==SLOT_NAMES[3] and not research.item_unlocked(player.force,PROM_ITEM) then return end
  if item then
    if not research.item_unlocked(player.force,item) then return end
    if slot_name==SLOT_NAMES[3] then
      if item~=PROM_ITEM then return end
    elseif not component_key_from_item(item) then return end
  end
  slot.tags={ete_fixed_slot=true,item=item}
  if item and slot_name~=SLOT_NAMES[3] then
    local other=find_child(frame,slot_name==SLOT_NAMES[1] and SLOT_NAMES[2] or SLOT_NAMES[1])
    if slot_item(other)==item then
      other.tags={ete_fixed_slot=true}
      player.print({"ete.duplicate-cleared"})
    end
  end
  close_component_picker(player)
  refresh_gui(player)
end
local function open_component_picker(player, slot_name)
  local frame=player.gui.screen[GUI_NAME]
  local entity=storage.ete_open_entities and storage.ete_open_entities[player.index]
  if not (frame and frame.valid and same_viewed_surface(player,entity)) then destroy_gui(player); return end
  if slot_name==SLOT_NAMES[3] and not research.item_unlocked(player.force,PROM_ITEM) then return end
  local old=player.gui.screen[PICKER_NAME]
  local same=old and old.valid and old.tags.slot==slot_name
  close_component_picker(player)
  if same then return end
  local picker=player.gui.screen.add{type="frame",name=PICKER_NAME,direction="vertical",tags={slot=slot_name}}
  picker.style.padding=5; picker.style.width=PICKER_WIDTH
  picker.style.horizontally_stretchable=false; picker.style.vertically_stretchable=false
  local quality=thruster_quality(entity)
  local column=picker.add{type="flow",name="ete-picker-column",direction="vertical"}
  column.style.vertical_spacing=4; column.style.horizontal_align="center"
  local items={}
  if slot_name==SLOT_NAMES[3] then items[1]=PROM_ITEM
  else
    for _,key in ipairs(COMPONENTS) do
      local item=COMPONENT_ITEMS[key]
      if research.item_unlocked(player.force,item) then items[#items+1]=item end
    end
  end
  local inv=platform_inventory(entity)
  for _,item in ipairs(items) do
    local stock=inv and inv.get_item_count{name=item,quality=quality} or 0
    local button=column.add{type="sprite-button",name="ete-pick-component-"..item,sprite="item/"..item,quality=quality,
      number=stock,style="slot_button",tags={slot=slot_name,item=item},
      tooltip={"",{"item-name."..item}," · ",quality_caption(quality),"\n",{"item-description."..item}}}
    button.style.width=40; button.style.height=40
  end
  local empty=column.add{type="sprite-button",name="ete-pick-component-clear",style="slot_button",tags={slot=slot_name},tooltip={"ete.component-picker-clear"}}
  empty.style.width=40; empty.style.height=40
  position_component_picker(player,frame,picker)
end

-- Shared installation routine: pays the component diff from the platform hub
-- and swaps the entity prototype. Returns the replacement entity or nil.
local function apply_configuration(player, entity, modules, promethium, batch)
  if not valid_thruster(entity) then return nil end
  local locked
  if not batch then locked=research.missing_technology(entity.force,modules,promethium) end
  if locked then
    if player then player.print(research_required(locked)) end
    return nil
  end
  local unpaid=unpaid_for(entity)
  if unpaid and entity.name~=variant_name(modules,promethium) then
    if player then player.print({"ete.unpaid-waiting"}) end
    return nil
  end
  local old = paid_loadout(entity)
  local inv = batch and batch.inv or platform_inventory(entity)
  if not inv then
    if player then player.print({"ete.no-platform-inventory"}) end
    return nil
  end
  local quality, paid_quality = thruster_quality(entity), installed_quality(entity)
  local same_quality = quality == paid_quality
  local old_set, new_set = {}, {}
  for _, key in ipairs(old.modules) do old_set[COMPONENT_ITEMS[key]] = true end
  if old.promethium then old_set[PROM_ITEM] = true end
  for _, key in ipairs(modules) do new_set[COMPONENT_ITEMS[key]] = true end
  if promethium then new_set[PROM_ITEM] = true end

  -- All new subsystems, including the core, must match the target thruster.
  -- In legacy mismatched loadouts, retained slots also require new parts.
  if not batch then
    local missing = missing_parts(inv, entity, modules, promethium)
    if #missing > 0 then report_missing(player, missing, quality); return nil end
  end
  local old_unit = entity.unit_number
  if not unpaid and entity.name == variant_name(modules, promethium) and (same_quality or not next(old_set)) then
    clear_pending(old_unit)
    discover(entity, player)
    return entity, {}, {}
  end

  local returned, consumed = {}, {}
  local function rollback()
    local function revert(method,stack)
      local ok,count=safe_call(inv,method,stack)
      if not ok or count~=stack.count then
        log("[ETE] Inventory rollback incomplete: unit="..tostring(old_unit).." operation="..method.." item="..stack.name.." quality="..stack.quality.." expected="..stack.count.." actual="..tostring(count))
      end
    end
    for _, stack in ipairs(returned) do revert("remove",stack) end
    for _, stack in ipairs(consumed) do revert("insert",stack) end
  end
  -- Pay first to free hub space for the parts being removed. The complete
  -- deficit was checked above; rollback uses exactly the original qualities.
  for name in pairs(new_set) do
    if not same_quality or not old_set[name] then
      local stack = {name=name, count=1, quality=quality}
      if inv.remove(stack) ~= 1 then
        rollback()
        report_missing(player, {name}, quality)
        return nil
      end
      consumed[#consumed+1] = stack
    end
  end
  for name in pairs(old_set) do
    if not same_quality or not new_set[name] then
      local stack = {name=name, count=1, quality=paid_quality}
      if inv.insert(stack) ~= 1 then
        rollback()
        if player then player.print({"ete.inventory-full"}) end
        return nil
      end
      returned[#returned+1] = stack
    end
  end

  -- Same prototype with legacy parts: no entity swap necessary, but payment
  -- and provenance must still be updated. No free quality promotion.
  local replacement
  if entity.name == variant_name(modules, promethium) then
    if unpaid then
      local ok=pcall(function() entity.disabled_by_script=false end)
      if not ok or safe_get(entity,"disabled_by_script")~=false then rollback(); return nil end
      history.trace("pending configured thruster paid in place unit="..old_unit)
    end
    replacement = entity
    lifecycle.track(entity)
    storage.ete_loadouts[old_unit] = {modules=copy_modules(modules), promethium=promethium, component_quality=quality}
  else
    replacement = replace_thruster(entity, modules, promethium, true)
  end
  if not replacement then rollback(); return nil end
  clear_pending(old_unit)
  discover(replacement, player)
  return replacement, consumed, returned
end

-- Persist the requested loadout on the actual built entity, not its position.
-- Each motor is independent: consume no parts until its entire deficit is available.
local function enqueue_build(entity, modules, promethium, unpaid)
  if not entity.unit_number then return end
  storage.ete_pending_builds = storage.ete_pending_builds or {}
  lifecycle.track(entity)
  storage.ete_pending_builds[entity.unit_number] = {
    entity=entity, modules=copy_modules(modules), promethium=promethium, unpaid=unpaid==true
  }
  storage.ete_queue_dirty=true
  storage.ete_queue_next_poll=nil
  queue_view.mark(entity)
end

-- Bounded, resumable sweep. Only queued entities are visited. A blocked queue
-- sleeps for one second after a full pass; stock/research caches live one tick.
local function process_pending_builds(tick)
  local pending=storage.ete_pending_builds
  if not pending or not next(pending) then
    storage.ete_queue_sweep=nil; storage.ete_queue_next_poll=nil
    return
  end
  -- Spread even failed checks over time; do not run a full sweep in a single tick.
  if tick % 5 ~= 0 then return end
  local sweep=storage.ete_queue_sweep
  if not sweep then
    if storage.ete_queue_next_poll and tick<storage.ete_queue_next_poll then return end
    local units={}
    for unit in pairs(pending) do units[#units+1]=unit end
    table.sort(units)
    sweep={units=units,index=1}
    storage.ete_queue_sweep=sweep
  end
  local caches,unlocks,redo={}, {}, {}
  local attempts,transactions=0,0
  local budget=1
  if settings and settings.global and settings.global['ete-install-slice-budget'] then budget=settings.global['ete-install-slice-budget'].value end
  budget=math.max(1,math.min(3,budget))
  while sweep.index<=#sweep.units and attempts<8 and transactions<budget do
    local unit=sweep.units[sweep.index]; sweep.index=sweep.index+1; attempts=attempts+1
    local request=pending[unit]
    if request then
      local entity=request.entity
      if not valid_thruster(entity) then
        clear_pending(unit)
        if storage.ete_loadouts then storage.ete_loadouts[unit]=nil end
      elseif entity.to_be_deconstructed() then
        queue_view.clear_marker(unit)
      else
        queue_view.mark(entity)
        local allowed=request.unpaid or entity.name==variant_name(request.modules,request.promethium)
        if not allowed then
          local user=safe_get(entity,'last_user')
          local index=safe_get(user,"index") or 0
          if redo[index]==nil then redo[index]=history.redo_pending(user)==true end
          allowed=not redo[index]
        end
        if allowed then
          local surface=entity.surface.index
          local cache=caches[surface]
          if not cache then cache={inv=platform_inventory(entity),stock={}}; caches[surface]=cache end
          local inv=cache.inv
          local design=variant_name(request.modules,request.promethium)
          local key=entity.force.index..':'..design
          if unlocks[key]==nil then unlocks[key]=not research.missing_technology(entity.force,request.modules,request.promethium) end
          local function count_item(item,quality)
            local k=item..':'..quality
            if cache.stock[k]==nil then cache.stock[k]=inv.get_item_count{name=item,quality=quality} end
            return cache.stock[k]
          end
          if inv and inv.valid and unlocks[key] and #missing_parts(inv,entity,request.modules,request.promethium,count_item)==0 then
            -- Final removals/inserts are still individual atomic transactions.
            transactions=transactions+1
            local replacement,paid,returned=apply_configuration(nil,entity,request.modules,request.promethium,cache)
            if replacement then
              -- In-place payment invokes no native replacement callbacks. For
              -- swaps, invalidate the tick caches: other mods may have reacted.
              if replacement==entity then
                for _,stack in ipairs(paid or {}) do local k=stack.name..':'..stack.quality; if cache.stock[k]~=nil then cache.stock[k]=cache.stock[k]-stack.count end end
                for _,stack in ipairs(returned or {}) do local k=stack.name..':'..stack.quality; if cache.stock[k]~=nil then cache.stock[k]=cache.stock[k]+stack.count end end
              else
                caches={}; unlocks={}; redo={}
              end
              install_notices.record(replacement,paid,tick)
              for index,opened in pairs(storage.ete_open_entities or {}) do
                if opened==entity then local player=game.get_player(index); if player then destroy_gui(player) end end
              end
            else
              -- Rollback or rejected swap: read fresh state next attempt.
              caches={}; unlocks={}; redo={}
            end
          end
        end
      end
    end
  end
  if sweep.index>#sweep.units then
    storage.ete_queue_sweep=nil
    storage.ete_queue_next_poll=tick+60
  end
end

local function apply_from_gui(player, remove_all, close_after)
  local frame = player.gui.screen[GUI_NAME]
  local entity = storage.ete_open_entities and storage.ete_open_entities[player.index]
  if not (frame and frame.valid and same_viewed_surface(player,entity)) then destroy_gui(player); return end
  local modules, promethium = {}, false
  if not remove_all then
    local first = selected_module(frame, "ete-slot-one")
    local second = selected_module(frame, "ete-slot-two")
    if first and first == second then
      player.print({"ete.duplicate-component"})
      return
    end
    modules = sorted_modules(first, second)
    local prom_slot = find_child(frame, "ete-promethium-slot")
    promethium = slot_item(prom_slot) == PROM_ITEM
  end

  local replacement = apply_configuration(player, entity, modules, promethium)
  if not replacement then refresh_gui(player); return end
  storage.ete_open_entities[player.index] = replacement
  player.print({"ete.applied"})
  if close_after then destroy_gui(player)
  else open_gui(player, replacement) end
end

-- ETE hooks into the native entity-settings controls (not blueprint copy/paste).
-- The source/target are resolved from the entity under the cursor.
local function thruster_under_cursor(player, event)
  local selected=player.selected
  if selected and selected.valid then
    if valid_thruster(selected) then return selected end
    return nil -- Do not search past a selected entity belonging to another mod.
  end
  local position = event.cursor_position
  if not position or not player.surface then return nil end
  local found = player.surface.find_entities_filtered{
    position = position, radius = 0.75, type = "thruster"
  }
  for _,entity in ipairs(found or {}) do if valid_thruster(entity) then return entity end end
end

local function on_copy_settings(event)
  local player = game.get_player(event.player_index)
  if not player or event.in_gui then return end
  local entity = thruster_under_cursor(player, event)
  if not valid_thruster(entity) then
    if storage.ete_clipboard then storage.ete_clipboard[player.index]=nil end
    return
  end

  local loadout = pending_for(entity) or get_loadout(entity)
  storage.ete_clipboard = storage.ete_clipboard or {}
  storage.ete_clipboard[player.index] = {
    modules = copy_modules(loadout.modules),
    promethium = loadout.promethium == true
  }
  player.print({"ete.copied"})
end

local function on_paste_settings(event)
  local player = game.get_player(event.player_index)
  if not player or event.in_gui then return end
  local clipboard = storage.ete_clipboard and storage.ete_clipboard[player.index]
  if not clipboard then return end

  local entity = thruster_under_cursor(player, event)
  if not valid_thruster(entity) then return end

  -- Defer the entity replacement until the next tick. The linked custom input
  -- fires before Factorio's own paste action; replacing the entity immediately
  -- here could invalidate the target before vanilla has finished its work.
  storage.ete_pending_pastes = storage.ete_pending_pastes or {}
  storage.ete_pending_pastes[#storage.ete_pending_pastes + 1] = {
    entity = entity,
    player_index = player.index,
    modules = copy_modules(clipboard.modules),
    promethium = clipboard.promethium == true
  }
end

local function process_pending_pastes()
  local pending = storage.ete_pending_pastes
  if not pending or #pending == 0 then return end
  storage.ete_pending_pastes = {}

  for _, request in ipairs(pending) do
    local entity = request.entity
    if valid_thruster(entity) then
      local player = game.get_player(request.player_index)
      if player and player.valid and player.force.index==entity.force.index then
        local replacement = apply_configuration(player, entity, request.modules, request.promethium)
        if replacement then player.print({"ete.pasted"}) end
      end
    end
  end
end

local CATALOG = catalog_gui.name
-- Preferences are plain per-player save data, never GUI or rendering objects.
local function remember_catalog(player)
  local frame=player.gui.screen[CATALOG]
  local state=analysis.snapshot(frame)
  local tabs=frame and frame.valid and frame["ete-catalog-tabs"]
  if not (state and tabs and tabs.valid and type(state.selected)=="table") then return end
  local selected={}
  local counts={}
  if type(state.counts)=="table" then
    for name,n in pairs(state.counts) do
      if type(name)=="string" and thruster_array.valid_count(n) then counts[name]=n end
    end
  end
  for i,name in ipairs(state.selected) do
    if i>analysis.limit then break end
    if type(name)=="string" then selected[#selected+1]=name end
  end
  storage.ete_catalog_preferences=storage.ete_catalog_preferences or {}
  storage.ete_catalog_preferences[player.index]={
    selected=selected,counts=counts,fill=state.fill,consumption=state.consumption,thrust=state.thrust,
    mode=state.mode,metric=state.metric,tab=tabs.selected_tab_index==2 and 2 or 1
  }
end
local function close_catalog(player)
  remember_catalog(player)
  local frame = player.gui.screen[CATALOG]
  if frame and frame.valid then frame.destroy() end
  analysis_graph.release(player.index)
end
-- Dev builds share 1.1.0; safely discard obsolete presentation widgets even
-- when configuration_changed is not raised. Never apply a retired draft.
local function retire_legacy_views(player)
  local frame=player.gui.screen[CATALOG]
  if frame and frame.valid then
    local panel=analysis.panel(frame)
    if not (panel and panel["ete-analysis-graph"] and panel.tags.layout==analysis.layout) then close_catalog(player) end
  end
  local bench=player.gui.screen[GUI_NAME]
  if bench and bench.valid and (bench["ete-performance-simulator"] or find_child(bench,"ete-sim-open")) then destroy_gui(player) end
end
local function catalog_qualities(force)
  local result = {}
  for name, prototype in pairs(prototypes.quality) do
    if not prototype.hidden and force.is_quality_unlocked(name) then
      result[#result+1] = {name=name, level=prototype.level, label=prototype.localised_name}
    end
  end
  table.sort(result, function(a,b) if a.level==b.level then return a.name<b.name end return a.level<b.level end)
  if #result==0 then result[1]={name="normal",label={"quality-name.normal"},level=0} end
  return result
end
local function catalog_performance_tooltip(name, design, quality, cost, reference, reference_stats, quality_factor)
  local stats=read_performance(prototypes.entity[name],design.modules,design.promethium,reference,quality_factor)
  local function delta(value, base, lower_is_better)
    local change=(value/base-1)*100
    if math.abs(change)<0.05 then return "[color=0.65,0.70,0.73]0.0%[/color]" end
    local good=(lower_is_better and change<0) or (not lower_is_better and change>0)
    return string.format("[color=%s]%+.1f%%[/color]",good and "0.60,0.86,0.50" or "1,0.42,0.35",change)
  end
  local synergy = performance.synergy(design.modules)
  local family = synergy and synergy.id or design.modules[1] or "resonance"
  local flavor = {"ete.thruster-flavor-"..family..(design.promethium and "-r3" or "")}
  return {"", {"", prototypes.entity[name].localised_name,"\n",quality_caption(quality),"\n\n",flavor},"\n\n",{"ete.catalog-cost",cost},
    "\n\n",synergy_caption(design.modules,design.promethium),
    "\n",{"ete.catalog-comparison-heading"},
    "\n",{"ete.catalog-comparison-thrust",string.format("%.2f",stats.min_thrust),string.format("%.2f",stats.thrust)},
    "\n",{"ete.catalog-comparison-thrust-delta",delta(stats.min_thrust,reference_stats.min_thrust,false),delta(stats.thrust,reference_stats.thrust,false)},
    "\n",{"ete.catalog-comparison-flow",delta(stats.min_usage,reference_stats.min_usage,true),delta(stats.usage,reference_stats.usage,true)},
    "\n",{"ete.catalog-comparison-efficiency",delta(stats.min_efficiency,reference_stats.min_efficiency,false),delta(stats.efficiency,reference_stats.efficiency,false)},
    "\n",{"ete.catalog-comparison-note"}}
end
local function open_catalog(player, requested_quality)
  close_catalog(player)
  local previous_analysis=storage.ete_catalog_preferences and storage.ete_catalog_preferences[player.index]
  local previous_tab=previous_analysis and previous_analysis.tab or 1
  if not research.is_unlocked(player.force) then player.print({"ete.bench-research-required"}); return end
  destroy_gui(player)
  local qualities=catalog_qualities(player.force)
  storage.ete_catalog_quality=storage.ete_catalog_quality or {}
  local selected=requested_quality or storage.ete_catalog_quality[player.index] or "normal"
  local allowed=false
  for _,q in ipairs(qualities) do if q.name==selected then allowed=true end end
  if not allowed then selected=qualities[1].name end
  storage.ete_catalog_quality[player.index]=selected
  local vanilla=prototypes.entity["thruster"]
  local reference=curve.reference_curve(vanilla)
  local level=safe_get(prototypes.quality[selected],"level")
  local quality_factor=curve.quality_factor(level)
  local reference_stats=read_performance(vanilla,{},false,reference,quality_factor)


  local designs=storage.ete_discovered and storage.ete_discovered[player.force.index] or {}
  local families,keys=catalog_gui.families(function(name) return prototypes.entity[name]~=nil end)
  local frame=catalog_gui.build(player.gui.screen,{
    qualities=qualities, selected=selected, quality_caption=quality_caption,
    designs=designs, families=families, keys=keys,
    tab_index=previous_tab,resolution=player.display_resolution,display_scale=player.display_scale,
    analysis=function(panel)
      analysis.build(panel,player.force,storage.ete_discovered,prototypes.entity,prototypes.quality,selected,previous_analysis)
    end,
    entity_name=function(name) return prototypes.entity[name].localised_name end,
    slot_info=function(name,modules,prom,d)
      local locked=research.missing_technology(player.force,modules,prom)
      local tooltip=locked and {"",research_required(locked),"\n",{"ete.catalog-undiscovered-hint"}} or {"ete.catalog-undiscovered-hint"}
      if d and not locked then
        local cost={"", "[item=thruster]"}
        for _,key in ipairs(modules) do cost[#cost+1]=" [item="..COMPONENT_ITEMS[key].."]" end
        if prom then cost[#cost+1]=" [item="..PROM_ITEM.."]" end
        tooltip=catalog_performance_tooltip(name,d,selected,cost,reference,reference_stats,quality_factor)
      end
      return locked,tooltip
    end
  })
  player.opened=frame
  remember_catalog(player)
end
local function place_catalog_design(player, element)
  local frame=player.gui.screen[CATALOG]
  if not (frame and frame.valid and research.is_unlocked(player.force)) then return end
  local name=element.tags.design
  local design=storage.ete_discovered and storage.ete_discovered[player.force.index] and storage.ete_discovered[player.force.index][name]
  local quality=frame.tags.quality
  if not design or not quality or not player.force.is_quality_unlocked(quality) then return end
  local locked=research.missing_technology(player.force,design.modules,design.promethium)
  if locked then player.print(research_required(locked)); return end
  if not visibility.can_select(player.force,storage.ete_discovered,name) then return end
  -- Use the same native item ghost as Q, not a paste blueprint. The prototype
  -- encodes the design; existing native ghost/build handlers supply its tags
  -- and charge the base motor and components. Never issue a configured item.
  local ok, selected=pcall(pipette.select_ghost,player,name,quality)
  if ok and selected then
    close_catalog(player)
  else
    log("[ETE] Catalog selection failed: "..tostring(selected))
    player.print({"ete.catalog-failed"})
  end
end

local normalize_engineered_ghost

local function initialise_storage()
  storage.ete_loadouts = storage.ete_loadouts or {}
  storage.ete_open_entities = storage.ete_open_entities or {}
  storage.ete_clipboard = storage.ete_clipboard or {}
  storage.ete_pending_pastes = storage.ete_pending_pastes or {}
  storage.ete_pending_builds = storage.ete_pending_builds or {}
  storage.ete_discovered = storage.ete_discovered or {}
end
-- The guide is visible from the start. Only the bench shortcut and chat
-- reminder are research-gated; preserve existing notification state.
local function notify_engineering_guide(player)
  if not (player and player.connected) then return end
  local unlocked=research.is_unlocked(player.force)
  player.set_shortcut_available(CATALOG, unlocked)
  if not unlocked then return end
  storage.ete_guide_notified_235 = storage.ete_guide_notified_235 or {}
  local key = player.index .. ":" .. player.force.index
  if storage.ete_guide_notified_235[key] then return end
  player.print({"ete.engineering-guide-notification"})
  storage.ete_guide_notified_235[key] = true
end

local function sync_all_design_visibility()
  for _,force in pairs(game.forces) do
    visibility.sync_force(force,storage.ete_discovered)
  end
  storage.ete_design_visibility_revision=1
end

local function initialise_and_notify()
  analysis_graph.reset()
  initialise_storage()
  storage.ete_queue_sweep=nil
  storage.ete_queue_next_poll=nil
  lifecycle.reset_index()
  local live={}
  for unit,request in pairs(storage.ete_pending_builds) do
    if valid_thruster(request.entity) and request.entity.unit_number==unit then
      lifecycle.track(request.entity)
    else
      clear_pending(unit)
    end
  end
  queue_view.sync_markers()
  -- Discard only the obsolete one-tick history bookkeeping from 0.5.14.
  -- Pending builds, installed loadouts and native history are left intact.
  storage.ete_history_captures=nil
  storage.ete_history_replay_ticks=nil
  storage.ete_history_observations=nil
  -- Import designs still installed in existing saves (not designs lost before this version).
  storage.ete_importing_discoveries=true
  for _, surface in pairs(game.surfaces) do
    if surface.platform or next(storage.ete_loadouts) then
      for _, entity in ipairs(surface.find_entities_filtered{type="thruster"}) do
        if valid_thruster(entity) then
          local unit=entity.unit_number
          if unit and storage.ete_loadouts[unit] then
            live[unit]=true
            lifecycle.track(entity)
          end
          if surface.platform then discover(entity) end
        end
      end
    end
    if surface.platform then
      -- Rescue old ETE ghosts stranded before this update; ordinary ghosts
      -- and actual engines are never recreated by this pass.
      local names={}
      for name, prototype in pairs(prototypes.entity) do
        if string.find(name,"ete-thruster-",1,true)==1 and prototype.type=="thruster" then
          names[#names+1]=name
        end
      end
      if #names>0 then
        for _, ghost in ipairs(surface.find_entities_filtered{type="entity-ghost",ghost_name=names}) do
          normalize_engineered_ghost(ghost)
        end
      end
    end
  end
  for unit in pairs(storage.ete_loadouts) do
    if not live[unit] then storage.ete_loadouts[unit]=nil end
  end
  storage.ete_importing_discoveries=nil
  sync_all_design_visibility()
  for _, player in pairs(game.connected_players) do
    destroy_gui(player)
    close_catalog(player)
    queue_view.close(player)
    notify_engineering_guide(player)
  end
end
script.on_init(initialise_and_notify)
script.on_configuration_changed(initialise_and_notify)
local function on_design_research_changed(event)
  for _, name in ipairs(research.technologies) do
    if event.research.name == name then
      local force=event.research.force
      visibility.sync_force(force,storage.ete_discovered)
      for _, player in pairs(force.connected_players) do
        close_catalog(player)

        notify_engineering_guide(player)
      end
      return
    end
  end
end
script.on_event(defines.events.on_research_finished,on_design_research_changed)
script.on_event(defines.events.on_research_reversed,on_design_research_changed)
local function on_design_force_reset(event)
  analysis_graph.hide_surface(event.force)
  visibility.sync_force(event.force,storage.ete_discovered)
  for _,player in pairs(event.force.connected_players) do close_catalog(player) end
end
script.on_event(defines.events.on_force_created,on_design_force_reset)
script.on_event(defines.events.on_force_reset,on_design_force_reset)
script.on_event(defines.events.on_technology_effects_reset,on_design_force_reset)
script.on_event(defines.events.on_player_joined_game, function(event)
  local player=game.get_player(event.player_index)
  if player then retire_legacy_views(player);notify_engineering_guide(player) end
end)
script.on_event(defines.events.on_player_left_game, function(event)
  local player=game.get_player(event.player_index)
  if player then close_catalog(player) else analysis_graph.release(event.player_index) end
end)
local function update_analysis_zoom(event)
  local player=game.get_player(event.player_index)
  local frame=player and player.gui.screen[CATALOG]
  if frame then catalog_gui.fit(frame,player.display_resolution,player.display_scale) end
  local panel=analysis.panel(frame)
  if panel then analysis_graph.update_zoom(panel["ete-analysis-graph"]) end
end
if defines.events.on_player_display_density_scale_changed then
  script.on_event(defines.events.on_player_display_density_scale_changed,update_analysis_zoom)
end
script.on_event(defines.events.on_player_changed_force, function(event)
  local player=game.get_player(event.player_index)
  if player then close_catalog(player); destroy_gui(player); notify_engineering_guide(player) end
end)
local function close_bench_on_view_change(event)
  local player=game.get_player(event.player_index)
  if player and storage.ete_open_entities and storage.ete_open_entities[player.index] then
    destroy_gui(player)
  end
end
script.on_event(defines.events.on_player_changed_surface,close_bench_on_view_change)
script.on_event(defines.events.on_player_controller_changed,close_bench_on_view_change)
script.on_event(defines.events.on_forces_merged,function(event)
  discovery.merge(storage.ete_discovered or {},event.source_index,event.destination.index)
  visibility.sync_force(event.destination,storage.ete_discovered)
  for _,player in pairs(event.destination.connected_players) do close_catalog(player) end
end)
script.on_event(defines.events.on_lua_shortcut, function(event)
  if event.prototype_name == CATALOG then
    local player=game.get_player(event.player_index)
    if player then open_catalog(player) end
  end
end)
script.on_event("ete-open-catalog", function(event)
  local player = game.get_player(event.player_index)
  if player then open_catalog(player) end
end)
script.on_event("ete-open-interface", function(event)
  local player = game.get_player(event.player_index)
  if not player then return end
  local frame = player.gui.screen[GUI_NAME]
  if frame and frame.valid then return end
  local entity = player.selected
  if valid_thruster(entity) then open_gui(player, entity)
  else player.print({"ete.select-thruster"}) end
end)
-- The linked native control fires before the internal GUI close action.
-- Record it only for the open bench; Escape and other close actions do not commit.
script.on_event("ete-confirm-gui", function(event)
  local player=game.get_player(event.player_index)
  if not player then return end
  local frame=player.gui.screen[GUI_NAME]
  if not (frame and frame.valid and player.opened==frame) or frame["ete-performance-simulator"] then return end
  storage.ete_confirm_ticks=storage.ete_confirm_ticks or {}
  storage.ete_confirm_ticks[player.index]=event.tick
end)
-- Refresh open presentation every three seconds; markers are maintained by the bounded queue sweep.
script.on_nth_tick(180, function()
  queue_view.refresh_all()
  for index in pairs(storage.ete_open_entities or {}) do
    local player=game.get_player(index)
    if player and player.connected and player.gui.screen[GUI_NAME] then
      refresh_gui(player)
    else
      storage.ete_open_entities[index]=nil
    end
  end
end)

script.on_event(defines.events.on_gui_click, function(event)
  local player = game.get_player(event.player_index)
  if not player or not event.element or not event.element.valid then return end
  local name=event.element.name
  local bench=player.gui.screen[GUI_NAME]
  if bench and bench.valid and bench["ete-performance-simulator"] then
    refresh_gui(player);return -- Old hidden bench actions must not apply a draft.
  end
  if name=="ete-sim-open" then refresh_gui(player);return end
  if name:find("ete-analysis-count-",1,true)==1 then
    local frame=player.gui.screen[CATALOG]
    if frame and frame.valid and not analysis.change_count(frame,event.element,player.force,storage.ete_discovered,prototypes.entity,prototypes.quality,frame.tags.quality,event.shift) then open_catalog(player) end
    remember_catalog(player)
    return
  end
  if name:find("ete-analysis-mode-",1,true)==1 then
    local frame=player.gui.screen[CATALOG]
    if frame and frame.valid and not analysis.change_mode(frame,event.element,player.force,storage.ete_discovered,prototypes.entity,prototypes.quality,frame.tags.quality) then open_catalog(player) end
    remember_catalog(player)
    return
  end
  if name:find("ete-analysis-metric-",1,true)==1 then
    local frame=player.gui.screen[CATALOG]
    if frame and frame.valid and not analysis.change_metric(frame,event.element,player.force,storage.ete_discovered,prototypes.entity,prototypes.quality,frame.tags.quality) then open_catalog(player) end
    remember_catalog(player)
    return
  end
  if name:find("ete-analysis-design-",1,true)==1 then
    local frame=player.gui.screen[CATALOG]
    if frame and frame.valid and not analysis.click(frame,event.element,player.force,storage.ete_discovered,prototypes.entity,prototypes.quality,frame.tags.quality) then
      open_catalog(player)
    end
    remember_catalog(player)
    return
  end
  if string.find(name,"ete-catalog-quality-button-",1,true)==1 then
    local q=event.element.tags.quality
    if q and player.force.is_quality_unlocked(q) and player.gui.screen[CATALOG] then open_catalog(player,q) end
  elseif name == "ete-catalog-refresh" then open_catalog(player)
  elseif name == "ete-catalog-icon" then place_catalog_design(player,event.element)
  elseif name==SLOT_NAMES[1] or name==SLOT_NAMES[2] or name==SLOT_NAMES[3] then
    if event.button==defines.mouse_button_type.right then select_component(player,name,nil)
    else open_component_picker(player,name) end
  elseif string.find(name,"ete-pick-component-",1,true)==1 then
    select_component(player,event.element.tags.slot,event.element.tags.item)
  elseif event.element.name == "ete-catalog-close" then close_catalog(player)
  elseif event.element.name == "ete-cancel-pending" then
    local entity=storage.ete_open_entities and storage.ete_open_entities[player.index]
    if same_viewed_surface(player,entity) and not unpaid_for(entity) then clear_pending(entity.unit_number); open_gui(player,entity) end
  elseif event.element.name == "ete-apply" then apply_from_gui(player, false)
  elseif event.element.name == "ete-remove" then apply_from_gui(player, true)
  elseif event.element.name == "ete-close" then destroy_gui(player) end
end)
script.on_event(defines.events.on_gui_confirmed,function(event)
  local player=game.get_player(event.player_index)
  local e=event.element
  if not (player and e and e.valid and e.name:match("^ete%-array%-count%-input%-%d+$")) then return end
  local frame=player.gui.screen[CATALOG]
  if frame and frame.valid and not analysis.confirm_count(frame,e,player.force,storage.ete_discovered,prototypes.entity,prototypes.quality,frame.tags.quality) then open_catalog(player) end
  remember_catalog(player)
end)
script.on_event(defines.events.on_gui_value_changed,function(event)
  local player=game.get_player(event.player_index)
  local e=event.element
  if not (player and e and e.valid and e.name=="ete-analysis-fill") then return end
  local frame=player.gui.screen[CATALOG]
  if frame and frame.valid and not analysis.change_fill(frame,e,player.force,storage.ete_discovered,prototypes.entity,prototypes.quality,frame.tags.quality) then open_catalog(player) end
  remember_catalog(player)
end)
script.on_event(defines.events.on_gui_selected_tab_changed,function(event)
  local player=game.get_player(event.player_index)
  local frame=player and player.gui.screen[CATALOG]
  if frame and frame.valid and event.element and event.element.valid and event.element==frame["ete-catalog-tabs"] then
    remember_catalog(player)
  end
end)
local function reposition_open_picker(event)
  local player=game.get_player(event.player_index)
  if not player then return end
  local frame=player.gui.screen[GUI_NAME]
  local picker=player.gui.screen[PICKER_NAME]
  if frame and frame.valid and picker and picker.valid then position_component_picker(player,frame,picker) end
end
script.on_event(defines.events.on_gui_location_changed, function(event)
  if event.element and event.element.valid and event.element.name==GUI_NAME then reposition_open_picker(event) end
end)
script.on_event(defines.events.on_player_display_resolution_changed, function(event)
  reposition_open_picker(event)
  update_analysis_zoom(event)
end)
script.on_event(defines.events.on_player_display_scale_changed, function(event)
  reposition_open_picker(event)
  update_analysis_zoom(event)
end)
script.on_event(defines.events.on_gui_closed, function(event)
  local player = game.get_player(event.player_index)
  if player then
    if safe_get(event.entity,"type")=="space-platform-hub" then queue_view.close(player) end
    local frame=player.gui.screen[GUI_NAME]
    if frame and frame.valid and event.element==frame then
      local confirmed=not frame["ete-performance-simulator"] and storage.ete_confirm_ticks and storage.ete_confirm_ticks[player.index]==event.tick
      if storage.ete_confirm_ticks then storage.ete_confirm_ticks[player.index]=nil end
      if confirmed then
        -- Recheck inventory and target immediately, not the last periodic refresh.
        refresh_gui(player)
        frame=player.gui.screen[GUI_NAME]
        if frame and frame.valid then
          local apply=find_child(frame,"ete-apply")
          if apply and apply.valid and apply.enabled then
            apply_from_gui(player,false,true)
          end
        end
      end
      -- Do not reopen a GUI during on_gui_closed. Cancel and failed confirms
      -- also clean up the draft and side picker, without consuming materials.
      destroy_gui(player)
    end
    local picker=player.gui.screen[PICKER_NAME]
    if picker and event.element==picker then close_component_picker(player) end
    local catalog=player.gui.screen[CATALOG]
    if catalog and event.element==catalog then close_catalog(player) end
  end
end)
-- Blueprint support:
-- Resolve source entities through the event mapping, persist the ETE loadout
-- as blueprint tags, and make the blueprint place a base thruster. This means
-- the design is reconstructed from components in the platform hub at build time.
script.on_event(defines.events.on_player_setup_blueprint, function(event)
  local blueprint = event.record or event.stack
  if not blueprint then return end

  local entities_ok, entities = safe_call(blueprint, "get_blueprint_entities")
  if not entities_ok or not entities then return end

  -- Factorio 2.1 exposes this as LuaLazyLoadedValue; keep compatibility with
  -- runtime versions that provide the dictionary directly.
  local mapping = event.mapping
  local mapping_get = safe_get(mapping, "get")
  if type(mapping_get) == "function" then
    local mapping_ok, resolved_mapping = safe_call(mapping, "get")
    if not mapping_ok then return end
    mapping = resolved_mapping
  end
  if not mapping then return end

  local tags_by_entity_number = {}
  local changed_entities = false

  for _, blueprint_entity in ipairs(entities) do
    local entity_number = blueprint_entity.entity_number
    local source = entity_number and mapping[entity_number]

    if valid_thruster(source) then
      local loadout = pending_for(source) or get_loadout(source)
      if #loadout.modules > 0 or loadout.promethium then
        -- Blueprint the configured entity; placeable_by still accepts the base item.
        blueprint_entity.name = variant_name(loadout.modules,loadout.promethium)
        local tags = blueprint_entity.tags or {}
        tags.ete_modules = loadout.modules
        tags.ete_promethium = loadout.promethium
        blueprint_entity.tags = tags
        tags_by_entity_number[entity_number] = tags
        changed_entities = true
      end
    end
  end

  if changed_entities then
    local set_ok = safe_call(blueprint, "set_blueprint_entities", entities, false)
    if not set_ok then
      game.print({"ete.blueprint-prototypes-failed"})
      return
    end

    for entity_number, tags in pairs(tags_by_entity_number) do
      local tags_ok = safe_call(blueprint, "set_blueprint_entity_tags", entity_number, tags)
      if not tags_ok then
        game.print({"ete.blueprint-tags-failed", entity_number})
      end
    end
  end
end)

-- Configured ghosts can now be supplied by a base thruster directly.
-- Never destroy/recreate them: native history retains their identity.
normalize_engineered_ghost = function(ghost, event_tags, player)
  if not (ghost and ghost.valid and ghost.type=="entity-ghost" and ghost.ghost_type=="thruster") then return false end
  local name=ghost.ghost_name
  if string.find(name,"ete-thruster-",1,true)~=1 or not ghost.surface.platform then return false end
  local actual=get_loadout({name=name})
  if name~=variant_name(actual.modules,actual.promethium) or not prototypes.entity[name] then return false end
  local tags={}
  for key,value in pairs(ghost.tags or {}) do tags[key]=value end
  for key,value in pairs(event_tags or {}) do tags[key]=value end
  local target=tagged_loadout(tags) or actual
  tags.ete_modules=copy_modules(target.modules)
  tags.ete_promethium=target.promethium
  ghost.tags=tags
  local last_user=player or safe_get(ghost,"last_user")
  history.placement(ghost,last_user,tags,"retain configured ghost")
  if name~=variant_name(target.modules,target.promethium) then history.remember_design(ghost,last_user,tags) end
  return true
end

local function install_or_queue(entity,loadout,player)
  if not valid_thruster(entity) or not entity.surface.platform then return end
  local modules,promethium=loadout.modules,loadout.promethium
  if unpaid_for(entity) then return end
  if entity.name==variant_name(modules,promethium) and installed_quality(entity)==thruster_quality(entity) then
    clear_pending(entity.unit_number); return
  end
  enqueue_build(entity,modules,promethium)
end
local function used_configured_item(event,entity)
  -- A legacy physical ETE item already contains its subsystems. New ghosts
  -- use the base item instead. Never refund unpaid pieces while normalising.
  local stack=event.stack
  if safe_get(stack,"name")==entity.name then return true end
  local consumed=event.consumed_items
  if consumed then
    local ok,count=safe_call(consumed,"get_item_count",{name=entity.name,quality=thruster_quality(entity)})
    if ok and type(count)=="number" and count>0 then return true end
  end
  return false
end
local function on_entity_built(event)
  local entity=event.entity
  local player=event.player_index and game.get_player(event.player_index) or nil
  if entity and entity.valid and entity.type=="entity-ghost" then
    if not normalize_engineered_ghost(entity,event.tags,player) and entity.valid and entity.ghost_name=="thruster" and entity.surface.platform then
      local tags=tagged_loadout(event.tags) and event.tags or entity.tags
      if tagged_loadout(tags) then history.remember_design(entity,player or safe_get(entity,"last_user"),tags) end
    end
    return
  end
  if not valid_thruster(entity) or not entity.surface.platform then return end
  local loadout=tagged_loadout(event.tags)
  if loadout or entity.name~="thruster" then history.placement(entity,player or safe_get(entity,"last_user"),event.tags,"built") end
  if loadout and entity.name~=variant_name(loadout.modules,loadout.promethium) then
    history.remember_design(entity,player or safe_get(entity,"last_user"),event.tags)
  end
  if entity.name~="thruster" then
    local actual=get_loadout(entity)
    if entity.name~=variant_name(actual.modules,actual.promethium) then return end
    -- ETE's own replacements don't raise a built event. Guard against duplicate
    -- events from other mods and legacy physical configured items.
    if unpaid_for(entity) then return end
    if storage.ete_loadouts and storage.ete_loadouts[entity.unit_number] then
      if loadout then install_or_queue(entity,loadout,player) end
      return
    end
    if used_configured_item(event,entity) then
      -- Legacy items came from older versions with normal-quality subsystems.
      storage.ete_loadouts=storage.ete_loadouts or {}
      lifecycle.track(entity)
      storage.ete_loadouts[entity.unit_number]={modules=copy_modules(actual.modules),promethium=actual.promethium,component_quality="normal"}
      discover(entity)
      if loadout then install_or_queue(entity,loadout,player) end
      return
    end
    -- A native ghost revived with a base thruster has not paid its components.
    -- Convert without refunds, then use the same paid path as a tagged blueprint.
    loadout=loadout or actual
    -- Every automatic configured rebuild enters the bounded queue, even when
    -- all components are already in stock. No bulk payment inside build events.
    -- If the full design is still unpaid, retain the native entity instead of
    -- invalidating the undo/redo action during a native reconstruction.
    if entity.name==variant_name(loadout.modules,loadout.promethium) then
      local ok=pcall(function() entity.disabled_by_script=true end)
      if ok and safe_get(entity,"disabled_by_script")==true then
        enqueue_build(entity,loadout.modules,loadout.promethium,true)
        history.trace("pending configured thruster retained disabled unit="..entity.unit_number)
        return
      end
    end
    -- Compatibility fallback: third argument is promethium, fourth is history.
    -- Never create a free resonance core during normalization.
    local original=entity
    entity=replace_thruster(entity,{},false,true)
    if not entity then
      if valid_thruster(original) then
        -- Do not permit a failed unpaid fallback to yield free components.
        local actual=get_loadout(original)
        enqueue_build(original,actual.modules,actual.promethium,true)
        safe_call(original,"order_deconstruction",original.force)
        log("[ETE history] unpaid normalization rejected; ordered deconstruction unit="..original.unit_number)
      end
      return
    end
    history.remember_design(entity,player or safe_get(entity,"last_user"),
      {ete_modules=copy_modules(loadout.modules),ete_promethium=loadout.promethium})
  end
  if loadout then install_or_queue(entity,loadout,player) end
end
script.on_event(defines.events.on_built_entity,on_entity_built)
script.on_event(defines.events.on_robot_built_entity,on_entity_built)
script.on_event(defines.events.on_space_platform_built_entity,on_entity_built)
if defines.events.on_blueprint_settings_pasted then
  script.on_event(defines.events.on_blueprint_settings_pasted,function(event)
    -- Native event for existing entities: do not treat their installed pieces
    -- as unpaid. A tagged design can reconfigure an existing ETE motor too.
    local entity=event.entity
    if entity and entity.valid and entity.type=="entity-ghost" then
      normalize_engineered_ghost(entity,event.tags,event.player_index and game.get_player(event.player_index) or nil)
      return
    end
    if not valid_thruster(entity) then return end
    local target=tagged_loadout(event.tags)
    if target then install_or_queue(entity,target,event.player_index and game.get_player(event.player_index) or nil) end
  end)
end
script.on_event(defines.events.script_raised_built,on_entity_built)
script.on_event(defines.events.script_raised_revive,on_entity_built)

-- These custom inputs are linked to the native entity-settings controls with
-- consuming="none", so Factorio's own copy/paste behavior remains enabled.
script.on_event("ete-copy-config", on_copy_settings)
script.on_event("ete-paste-config", on_paste_settings)
-- Native history events retain their original controls and design metadata.
if defines.events.on_undo_applied then
  script.on_event(defines.events.on_undo_applied,function(e)
    history.applied(e,"undo")
    history.preserve_redo(e,function(entity)
      local request=pending_for(entity)
      if request then return {ete_modules=copy_modules(request.modules),ete_promethium=request.promethium} end
    end)
  end)
end
if defines.events.on_redo_applied then
  script.on_event(defines.events.on_redo_applied,function(e)
    history.applied(e,"redo")
    history.restore_redo(e,function(entity,tags,player)
      local loadout=tagged_loadout(tags)
      if not loadout then return false end
      if entity.type=="entity-ghost" then
        local merged=entity.tags or {}
        -- Respect an existing explicit ETE design rather than overriding it.
        if not tagged_loadout(merged) then
          merged.ete_modules=copy_modules(loadout.modules)
          merged.ete_promethium=loadout.promethium
          entity.tags=merged
        end
        history.remember_design(entity,player,entity.tags)
        return true
      elseif valid_thruster(entity) and entity.name=="thruster" and not entity.to_be_deconstructed() then
        if not pending_for(entity) then enqueue_build(entity,loadout.modules,loadout.promethium) end
        history.remember_design(entity,player,tags)
        return true
      end
      return false
    end)
  end)
end
script.on_event(defines.events.on_tick,function(event)
  -- Dev ZIPs keep version 1.1.0; on_configuration_changed is not guaranteed
  -- when replacing a ZIP with identical metadata. Backfill once per save.
  if storage.ete_design_visibility_revision~=1 then sync_all_design_visibility() end
  if storage.ete_catalog_ui_revision~=6 then
    for _,player in pairs(game.connected_players) do retire_legacy_views(player) end
    storage.ete_catalog_ui_revision=6
  end
  process_pending_pastes(event)
  history.after_tick(event)
  process_pending_builds(event.tick)
  if event.tick%60==0 or (storage.ete_queue_dirty and not next(storage.ete_pending_builds or {})) then
    install_notices.flush(event.tick,storage.ete_pending_builds,valid_thruster,true)
    storage.ete_queue_dirty=nil
  end
end)

-- Recover the installed subsystems only when an actual configured thruster
-- item is produced by mining. Keep its prototype mining result unchanged
-- for Factoriopedia and compatibility with legacy configured inventory items.
-- The engine transfers this expandable buffer to the miner/platform hub.
local function on_thruster_mined(event)
  local entity = event.entity
  if not valid_thruster(entity) then return end
  if replacing_unit and entity.unit_number==replacing_unit then
    -- A player-attributed replacement must not return a second physical motor.
    -- Component payment/refund is handled exclusively by apply_configuration.
    if replacing_with_history and event.buffer and event.buffer.valid then
      event.buffer.clear()
    end
    return
  end
  local was_unpaid=unpaid_for(entity)
  clear_pending(entity.unit_number)
  local paid_quality = installed_quality(entity)
  if entity.unit_number and storage.ete_loadouts then
    storage.ete_loadouts[entity.unit_number] = nil
  end
  local loadout = get_loadout(entity)
  if #loadout.modules == 0 and not loadout.promethium then return end
  if entity.name ~= variant_name(loadout.modules, loadout.promethium) then return end
  local buffer = event.buffer
  if not (buffer and buffer.valid) then return end
  local parts = {}
  if not was_unpaid then
    for _, key in ipairs(loadout.modules) do parts[#parts + 1] = COMPONENT_ITEMS[key] end
    if loadout.promethium then parts[#parts + 1] = PROM_ITEM end
  end
  local original_size = #buffer
  for i = 1, original_size do
    local stack = buffer[i]
    if stack.valid_for_read and stack.name == entity.name then
      local original = {name=stack.name, count=stack.count,
        quality=stack.quality.name, health=stack.health}
      local base = {name="thruster", count=original.count,
        quality=original.quality, health=original.health}
      if stack.set_stack(base) then
        local inserted = {}
        local complete = true
        for _, name in ipairs(parts) do
          -- Return the actual paid quality, including normal legacy parts.
          local count = buffer.insert{name=name, count=original.count, quality=paid_quality}
          if count > 0 then inserted[#inserted + 1] = {name=name, count=count, quality=paid_quality} end
          if count ~= original.count then complete = false; break end
        end
        if not complete then
          -- Defensive fallback: retain the configured item instead of
          -- losing its components if the mining buffer rejects an insert.
          for _, item in ipairs(inserted) do buffer.remove(item) end
          buffer[i].set_stack(original)
          log("[ETE] Mining buffer rejected a subsystem; retained configured thruster.")
        end
      end
    end
  end
end
script.on_event(defines.events.on_player_mined_entity, on_thruster_mined)
script.on_event(defines.events.on_robot_mined_entity, on_thruster_mined)
script.on_event(defines.events.on_space_platform_mined_entity, on_thruster_mined)

-- Native post-destruction event: mining already handled its buffer. Never
-- refund anything here, even when the destruction was caused by another mod.
script.on_event(defines.events.on_object_destroyed,function(event)
  local unit=lifecycle.take(event.registration_number)
  if not unit then return end
  clear_pending(unit)
  if storage.ete_loadouts then storage.ete_loadouts[unit]=nil end
  for index,entity in pairs(storage.ete_open_entities or {}) do
    if not valid_thruster(entity) then
      local player=game.get_player(index)
      if player then destroy_gui(player) else storage.ete_open_entities[index]=nil end
    end
  end
end)

-- A removed surface cannot complete a pending installation. Discard its
-- undelivered chat summaries rather than announcing a completed queue.
local function clear_surface_notices(event)
  install_notices.clear_surface(event.surface_index)
  for index,state in pairs(storage.ete_analysis_render or {}) do
    if not state.surface.valid or state.surface.index==event.surface_index then
      local player=game.get_player(index)
      if player then close_catalog(player) else analysis_graph.release(index) end
    end
  end
end
script.on_event(defines.events.on_surface_deleted,clear_surface_notices)
script.on_event(defines.events.on_surface_cleared,clear_surface_notices)

script.on_event(defines.events.on_player_removed,function(event)
  local index=event.player_index
  analysis_graph.release(index)
  for _,key in ipairs({"ete_catalog_quality","ete_catalog_preferences","ete_clipboard","ete_open_entities","ete_confirm_ticks","ete_install_notices"}) do
    if storage[key] then storage[key][index]=nil end
  end
  local prefix=tostring(index)..":"
  for key in pairs(storage.ete_guide_notified_235 or {}) do
    if key:sub(1,#prefix)==prefix then storage.ete_guide_notified_235[key]=nil end
  end
end)


-- Read-only queue presentation. No new controls or changes to native logistics.
queue_view.configure{valid_thruster=valid_thruster,safe_get=safe_get,
  thruster_quality=thruster_quality,installed_quality=installed_quality,
  quality_caption=quality_caption,variant_name=variant_name,get_loadout=get_loadout,paid_loadout=paid_loadout,
  tagged_loadout=tagged_loadout,platform_inventory=platform_inventory,
  component_items=COMPONENT_ITEMS,prom_item=PROM_ITEM,research=research,redo_pending=history.redo_pending}
script.on_event(defines.events.on_gui_opened,queue_view.on_opened)

-- Native Q may choose a base placement item for an engineered entity.
script.on_event(defines.events.on_player_pipette, pipette.on_player_pipette)
