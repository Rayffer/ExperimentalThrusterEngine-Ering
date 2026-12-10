-- Catalog analysis: read-only gameplay; graph owns its rendering state.
local curve=require("shared.performance-curve")
local research=require("shared.research")
local visibility=require("scripts.design-visibility")
local catalog=require("shared.catalog-gui")
local constraints=require("shared.operating-constraints")
local graph=require("scripts.analysis-graph")
local array=require("shared.thruster-array")
local controls=require("shared.analysis-controls")
local M={name="ete-catalog-analysis",limit=4,layout=10}
local colors=graph.colors
local function engineered(name) return name:sub(1,13)=="ete-thruster-" end
local function allowed(force,db,entities,name)
  if type(name)~="string" then return false end
  local p=entities[name]
  if not (research.is_unlocked(force) and p and p.type=="thruster") then return false end
  if name=="thruster" then return true end
  if engineered(name) then return visibility.can_select(force,db,name) end
  -- Public third-party thruster prototypes are analytical references only.
  -- Do not expose hidden/internal prototypes or alter their research/recipes.
  return not p.hidden and not p.hidden_in_factoriopedia
end
local function sprite_path(name)
  if name=="thruster" or engineered(name) then return "item/"..name end
  -- An entity icon does not require the placing item to have the same name.
  local path="entity/"..name
  if helpers and helpers.is_valid_sprite_path and not helpers.is_valid_sprite_path(path) then return "item/thruster" end
  return path
end
local function rich_icon(name)
  if name=="thruster" or engineered(name) then return "[item="..name.."] " end
  return "[img="..sprite_path(name).."] "
end
local function quality_allowed(force,qualities,q)
  return q and qualities[q] and not qualities[q].hidden and force.is_quality_unlocked(q)
end
function M.choices(force,db,entities)
  local result={}
  local function add(n) if n and allowed(force,db,entities,n) then result[#result+1]=n end end
  add("thruster")
  local families,keys=catalog.families(function(n) return entities[n]~=nil end)
  for _,k in ipairs(keys) do local f=families[k];add(f.standard);add(f.resonant) end
  local external={}
  -- Ask the engine for thrusters, not every entity in large modpacks.
  local candidates=entities
  if prototypes and prototypes.get_entity_filtered then
    candidates=prototypes.get_entity_filtered{{filter="type",type="thruster"}}
  end
  for n,p in pairs(candidates) do
    if n~="thruster" and not engineered(n) and p.type=="thruster" and allowed(force,db,entities,n) then external[#external+1]=n end
  end
  table.sort(external)
  for _,n in ipairs(external) do result[#result+1]=n end
  return result
end
local function contains(list,value)
  for i,v in ipairs(list) do if v==value then return i end end
end
function M.normalize(choices,previous)
  local state={selected={},counts={},fill=50,consumption=60,thrust=6,mode="fill",metric="thrust",layout=M.layout}
  if previous and constraints.valid_mode(previous.mode) then state.mode=previous.mode end
  for _,m in ipairs({"consumption","thrust"}) do
    local x=previous and previous[m]
    if type(x)=="number" and x==x and x>=0 and x<math.huge then state[m]=x end
  end
  if previous and graph.valid_metric(previous.metric) then state.metric=previous.metric end
  if state.metric==state.mode then state.metric=state.mode=="thrust" and "consumption" or "thrust" end
  if previous and type(previous.fill)=="number" and previous.fill==previous.fill then state.fill=math.floor(math.max(0,math.min(100,previous.fill))+.5) end
  local initial=previous and previous.selected or {"thruster",choices[2]}
  if type(initial)=="table" then
    for _,n in ipairs(initial) do
      if #state.selected<M.limit and contains(choices,n) and not contains(state.selected,n) then state.selected[#state.selected+1]=n end
    end
  end
  -- Only retain valid quantities for currently authorized designs. Preserve a
  -- quantity across deselection, not across a lost discovery/authorization.
  if previous and type(previous.counts)=="table" then
    for _,n in ipairs(choices) do
      local count=array.count(previous.counts[n]);if count~=1 then state.counts[n]=count end
    end
  end
  return state
end
function M.evaluate(force,db,entities,qualities,name,q,fill,mode,count)
  if not allowed(force,db,entities,name) or not quality_allowed(force,qualities,q) then return nil,"unavailable" end
  local c,err=curve.read_curve(entities[name]);if not c then return nil,err end
  c=array.curve(c,count)
  local result=constraints.evaluate(c,qualities[q].level,mode or "fill",fill)
  return result,curve.find_peak_thrust(c,qualities[q].level)
end
function M.panel(frame)
  local tabs=frame and frame.valid and frame["ete-catalog-tabs"]
  local scroll=tabs and tabs.valid and tabs["ete-catalog-analysis-scroll"]
  local panel=scroll and scroll.valid and scroll[M.name] or tabs and tabs.valid and tabs[M.name]
  return panel and panel.valid and panel or nil
end
function M.snapshot(frame)
  local p=M.panel(frame)
  return p and p.tags or nil
end
local function label(parent,caption,color,width)
  local e=parent.add{type="label",caption=caption}
  if color then e.style.font_color=color end
  if width then e.style.width=width;e.style.single_line=false end
  return e
end
local function format(n,decimals)
  if not n then return "—" end
  if math.abs(n)>=1000000 then return string.format("%.5g",n) end
  return string.format("%."..decimals.."f",n)
end
function M.refresh(p,force,db,entities,qualities,q)
  if not (p and p.valid and research.is_unlocked(force) and quality_allowed(force,qualities,q)) then return false end
  if not (p["ete-analysis-graph"] and controls.mode_row(p,"metrics") and controls.mode_row(p,"modes") and p["ete-analysis-counts"]) then return false end
  local choices=M.choices(force,db,entities)
  local tags=p.tags
  if tags.layout~=M.layout then return false end
  -- A changed authorization set must not leave stale design names/buttons visible.
  if #choices~=#tags.choices then return false end
  for i,n in ipairs(choices) do if tags.choices[i]~=n then return false end end
  local state=M.normalize(choices,tags)
  state.choices=choices
  local buttons=p["ete-analysis-designs"]
  for i,n in ipairs(choices) do
    local b=buttons["ete-analysis-design-"..i]
    local selected=contains(state.selected,n)
    b.toggled=selected~=nil;b.enabled=selected~=nil or #state.selected<M.limit;b.quality=q
  end
  local count_grid=p["ete-analysis-counts"]
  count_grid.visible=true
  for i=1,M.limit do
    local card=count_grid["ete-array-slot-"..i]
    local row=card["ete-array-controls"]
    local n=state.selected[i]
    local title=card["ete-array-name"]
    local icon=row["ete-array-icon"]
    local input=row["ete-array-count-input-"..i]
    local minus=row["ete-analysis-count-minus-"..i]
    local plus=row["ete-analysis-count-plus-"..i]
    if n then
      local count=array.count(state.counts[n])
      title.caption=controls.caption(colors[i],entities[n].localised_name)
      title.tooltip=entities[n].localised_name
      title.style.font_color={.92,.92,.92}
      icon.visible=true;icon.sprite=sprite_path(n);icon.tooltip=entities[n].localised_name
      input.enabled=true
      local text=array.count_text(count)
      if input.text~=text then input.text=text end
      input.tooltip={"ete.analysis-array-value",text}
      minus.enabled=count>array.minimum
      plus.enabled=count<array.maximum
    else
      title.caption={"ete.analysis-empty-slot",i}
      title.tooltip={"ete.analysis-empty-slot-hint"}
      title.style.font_color={.63,.67,.70}
      icon.visible=false;icon.tooltip={"ete.analysis-empty-slot-hint"}
      input.enabled=false; if input.text~="" then input.text="" end; input.tooltip={"ete.analysis-empty-slot-hint"}
      minus.enabled=false; plus.enabled=false
    end
  end
  local modes=controls.mode_row(p,"modes")
  for _,m in ipairs(constraints.modes) do modes["ete-analysis-mode-"..m].toggled=m==state.mode end
  local metrics=controls.mode_row(p,"metrics")
  for _,m in ipairs(graph.metric_buttons) do
    local b=metrics["ete-analysis-metric-"..m];b.visible=m~=state.mode;b.toggled=m==state.metric
  end
  local entries={}
  for i,n in ipairs(state.selected) do
    if allowed(force,db,entities,n) then
      local count=array.count(state.counts[n])
      local c=array.curve(curve.read_curve(entities[n]),count)
      entries[#entries+1]={name=n,index=i,count=count,display_name=entities[n].localised_name,curve=c,constraint=constraints.prepare(c,qualities[q].level,state.mode)}
    end
  end
  local cap=graph.domain(entries,state.mode,qualities[q].level)
  local slider=p["ete-analysis-fill"]
  local step=state.mode=="fill" and 1 or cap/1000
  -- Range transitions can shrink below the previous step. Change to a safe
  -- temporary step before setting the new range. Never mutate the range on drag.
  if slider.get_slider_maximum()~=cap or slider.get_slider_value_step()~=step then
    slider.set_slider_value_step(math.min(slider.get_slider_maximum(),cap)/1000)
    slider.set_slider_minimum_maximum(0,cap)
    slider.set_slider_value_step(step)
  end
  local target=math.min(cap,state[state.mode])
  if state.mode~="fill" then target=math.min(cap,math.floor(target/step+.5)*step) end
  slider.slider_value=target
  target=slider.slider_value;state[state.mode]=target;p.tags=state
  p["ete-analysis-fill-label"].caption={"ete.analysis-target-"..state.mode,state.mode=="fill" and target or format(target,3)}
  local footer=p["ete-analysis-footer"]
  footer["ete-analysis-summary"]["ete-analysis-mode-note"].caption={"ete.analysis-short-note-"..state.mode}
  footer["ete-analysis-summary"]["ete-analysis-mode-note"].tooltip={"ete.analysis-mode-note-"..state.mode}
  graph.refresh(p["ete-analysis-graph"],entries,state.metric,q,qualities[q].level,target,state.mode)
  local results=footer["ete-analysis-results"];results.clear()
  if #state.selected==0 then label(results,{"ete.analysis-empty"});return true end
  local table_=results.add{type="table",column_count=state.mode=="fill" and 6 or 7}
  table_.style.horizontal_spacing=3;table_.style.vertical_spacing=3
  local widths={design=state.mode=="fill" and 203 or 132,thrust=65,flow=65,effectivity=66,peak=65,["peak-fill"]=59,fill=74}
  for _,k in ipairs({"design","thrust","flow","effectivity","peak","peak-fill"}) do label(table_,{"ete.analysis-col-"..k},colors[2],widths[k]) end
  if state.mode~="fill" then label(table_,{"ete.analysis-col-fill"},colors[2],widths.fill) end
  for i,entry in ipairs(entries) do
    local c=entry.curve;local result,peak
    if c then
      if state.mode=="fill" then result=curve.evaluate(c,target/100,qualities[q].level)
      else result=constraints.solve(entry.constraint,target) end
      peak=curve.find_peak_thrust(c,qualities[q].level)
    end
    local name=label(table_,{"",rich_icon(entry.name),entry.display_name},colors[entry.index],widths.design)
    name.tooltip=entry.display_name
    if result then
      label(table_,format(result.thrust,3),nil,widths.thrust);label(table_,format(result.consumption,2),nil,widths.flow);label(table_,result.efficiency and format(result.efficiency*100,1).."%" or "—",nil,widths.effectivity)
    else
      name.tooltip={c and "ete.analysis-unreachable" or "ete.sim-unavailable"};for _,k in ipairs({"thrust","flow","effectivity"}) do label(table_,"—",nil,widths[k]) end
    end
    label(table_,peak and peak.attained and format(peak.thrust,3) or "—",nil,widths.peak);label(table_,peak and peak.attained and format(peak.fill*100,1).."%" or "—",nil,widths["peak-fill"])
    if state.mode~="fill" then
      local l=label(table_,result and format(result.fill*100,2).."%" or "—",not result and {1,.65,.3} or nil,widths.fill)
      if not result then l.tooltip={c and "ete.analysis-unreachable" or "ete.sim-unavailable"};name.caption={"",name.caption," [color=orange]![/color]"} end
    end
  end
  return true
end
function M.build(p,force,db,entities,qualities,q,previous)
  local choices=M.choices(force,db,entities);local state=M.normalize(choices,previous);state.choices=choices;p.tags=state
  p.style.vertical_spacing=5;p.style.width=controls.width
  local help=label(p,{"ete.analysis-help"},nil,graph.width);help.style.horizontally_squashable=true
  local grid=p.add{type="table",name="ete-analysis-designs",column_count=controls.columns(controls.width)};grid.style.horizontal_spacing=controls.icon_gap;grid.style.vertical_spacing=controls.icon_gap;grid.style.width=controls.width;grid.style.padding=2
  for i,n in ipairs(choices) do
    local b=grid.add{type="sprite-button",name="ete-analysis-design-"..i,style="slot_button",sprite=sprite_path(n),quality=q,tooltip=entities[n].localised_name}
    b.style.width=controls.icon_size;b.style.height=controls.icon_size;b.style.margin=0
  end
  controls.counts(p,M.limit,colors)
  controls.modes(p,state.mode,state.metric,constraints.modes,graph.metric_buttons,colors[2])
  local plot=p.add{type="flow",name="ete-analysis-graph",direction="vertical"};plot.style.vertical_spacing=2;plot.style.width=controls.width
  local fill= p.add{type="label",name="ete-analysis-fill-label",caption={"ete.analysis-fill",state.fill}}
  fill.style.font_color=colors[2]
  local slider=p.add{type="slider",name="ete-analysis-fill",minimum_value=0,maximum_value=100,value=state.fill,value_step=1}
  slider.style.width=controls.width
  local footer=p.add{type="flow",name="ete-analysis-footer",direction="horizontal"}
  footer.style.horizontal_spacing=8;footer.style.vertical_align="top";footer.style.width=controls.width
  local results=footer.add{type="flow",name="ete-analysis-results",direction="vertical"};results.style.width=548
  local summary=footer.add{type="frame",name="ete-analysis-summary",style="inside_shallow_frame_with_padding",direction="vertical"}
  summary.style.width=164;summary.style.padding=6
  local note=summary.add{type="label",name="ete-analysis-mode-note",caption={"ete.analysis-short-note-"..state.mode}}
  note.style.width=148;note.style.single_line=false;note.style.font_color=colors[2]
  local info=summary.add{type="label",caption={"ete.analysis-short-note"}}
  info.style.width=148;info.style.single_line=false;info.style.top_margin=4;info.style.font_color={.73,.76,.78};info.tooltip={"ete.analysis-note"}
  return M.refresh(p,force,db,entities,qualities,q)
end
function M.click(frame,e,force,db,entities,qualities,q)
  local p=M.panel(frame);if not p then return false end
  local i=tonumber(e.name:match("^ete%-analysis%-design%-(%d+)$"))
  local grid=p["ete-analysis-designs"]
  if not i or not grid or grid[e.name]~=e or not e.enabled then return false end
  local tags=p.tags;local n=tags.choices[i]
  if not allowed(force,db,entities,n) or not quality_allowed(force,qualities,q) then return false end
  local index=contains(tags.selected,n)
  if index then table.remove(tags.selected,index) elseif #tags.selected<M.limit then tags.selected[#tags.selected+1]=n end
  p.tags=tags;return M.refresh(p,force,db,entities,qualities,q)
end
-- Verify direct-child identity, current layout and authorization before editing.
local function count_row(frame,e,force,db,entities,qualities,q,i)
  local p=M.panel(frame)
  if not p or not e or not e.valid or not i or i<1 or i>M.limit or p.tags.layout~=M.layout then return end
  local grid=p["ete-analysis-counts"]
  local card=grid and grid["ete-array-slot-"..i]
  local row=card and card["ete-array-controls"]
  if not row or not card.visible or row[e.name]~=e then return end
  local tags=p.tags;local n=tags.selected[i]
  if not allowed(force,db,entities,n) or not quality_allowed(force,qualities,q) then return end
  return p,row,tags,n
end
local function save_count(p,tags,n,count,force,db,entities,qualities,q)
  local counts=tags.counts or {};counts[n]=count;tags.counts=counts;p.tags=tags
  return M.refresh(p,force,db,entities,qualities,q)
end
function M.change_count(frame,e,force,db,entities,qualities,q,shift)
  if not e or not e.valid or not e.enabled then return false end
  local direction,i=e.name:match("^ete%-analysis%-count%-(%a+)%-(%d+)$")
  i=tonumber(i)
  if direction~="minus" and direction~="plus" then return false end
  local p,row,tags,n=count_row(frame,e,force,db,entities,qualities,q,i)
  if not p then return false end
  local current=array.parse_count(row["ete-array-count-input-"..i].text) or array.count((tags.counts or {})[n])
  local delta=(shift and 10 or 1)*(direction:sub(1,4)=="plus" and 1 or -1)
  return save_count(p,tags,n,array.count(current+delta),force,db,entities,qualities,q)
end
function M.confirm_count(frame,e,force,db,entities,qualities,q)
  if not e or not e.valid or e.type~="textfield" then return false end
  local i=tonumber(e.name:match("^ete%-array%-count%-input%-(%d+)$"))
  local p,row,tags,n=count_row(frame,e,force,db,entities,qualities,q,i)
  if not p then return false end
  local count=array.parse_count(e.text)
  if not count then
    -- Keep the previous valid value on empty, zero or out-of-range input.
    e.text=array.count_text(array.count((tags.counts or {})[n]))
    return true
  end
  return save_count(p,tags,n,count,force,db,entities,qualities,q)
end
function M.change_metric(frame,e,force,db,entities,qualities,q)
  local p=M.panel(frame);if not p then return false end
  local m=e.name:match("^ete%-analysis%-metric%-(%a+)$")
  local row=controls.mode_row(p,"metrics")
  if not graph.valid_metric(m) or m==p.tags.mode or not row or row[e.name]~=e or not e.visible or not research.is_unlocked(force) or not quality_allowed(force,qualities,q) then return false end
  local tags=p.tags;tags.metric=m;p.tags=tags
  return M.refresh(p,force,db,entities,qualities,q)
end
function M.change_mode(frame,e,force,db,entities,qualities,q)
  local p=M.panel(frame);if not p then return false end
  local m=e.name:match("^ete%-analysis%-mode%-(%a+)$")
  local row=controls.mode_row(p,"modes")
  if not constraints.valid_mode(m) or not row or row[e.name]~=e or not research.is_unlocked(force) or not quality_allowed(force,qualities,q) then return false end
  local tags=p.tags;tags.mode=m
  -- Each criterion opens on the metric most useful to its decision.
  tags.metric=m=="thrust" and "consumption" or "thrust";p.tags=tags
  return M.refresh(p,force,db,entities,qualities,q)
end
function M.change_fill(frame,e,force,db,entities,qualities,q)
  local p=M.panel(frame);if not p or p["ete-analysis-fill"]~=e then return false end
  if not research.is_unlocked(force) or not quality_allowed(force,qualities,q) then return false end
  local tags=p.tags;if not constraints.valid_mode(tags.mode) then return false end;tags[tags.mode]=e.slider_value;p.tags=tags
  return M.refresh(p,force,db,entities,qualities,q)
end
return M
