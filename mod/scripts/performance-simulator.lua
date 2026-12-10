-- Catalog analysis: read-only gameplay; graph owns its rendering state.
local curve=require("shared.performance-curve")
local research=require("shared.research")
local visibility=require("scripts.design-visibility")
local catalog=require("shared.catalog-gui")
local constraints=require("shared.operating-constraints")
local graph=require("scripts.analysis-graph")
local array=require("shared.thruster-array")
local M={name="ete-catalog-analysis",limit=4,layout=7}
local colors=graph.colors
local function allowed(force,db,entities,name)
  if type(name)~="string" then return false end
  local p=entities[name]
  return research.is_unlocked(force) and p and p.type=="thruster" and (name=="thruster" or visibility.can_select(force,db,name)) and true or false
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
  local panel=tabs and tabs.valid and tabs[M.name]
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
  if not (p["ete-analysis-graph"] and p["ete-analysis-metrics"] and p["ete-analysis-modes"] and p["ete-analysis-counts"]) then return false end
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
  count_grid.visible=#state.selected>0
  for i=1,M.limit do
    local row=count_grid["ete-array-slot-"..i]
    local n=state.selected[i]
    row.visible=n~=nil
    if n then
      local count=array.count(state.counts[n])
      row["ete-array-icon"].sprite="item/"..n
      row["ete-array-icon"].tooltip=entities[n].localised_name
      local input=row["ete-array-count-input-"..i]
      local text=array.count_text(count)
      if input.text~=text then input.text=text end
      row["ete-analysis-count-minusbig-"..i].enabled=count>array.minimum
      row["ete-analysis-count-plusbig-"..i].enabled=count<array.maximum
      row["ete-analysis-count-minus-"..i].enabled=count>array.minimum
      row["ete-analysis-count-plus-"..i].enabled=count<array.maximum
    end
  end
  local modes=p["ete-analysis-modes"]
  for _,m in ipairs(constraints.modes) do modes["ete-analysis-mode-"..m].toggled=m==state.mode end
  local metrics=p["ete-analysis-metrics"]
  for _,m in ipairs(graph.metric_buttons) do
    local b=metrics["ete-analysis-metric-"..m];b.visible=m~=state.mode;b.toggled=m==state.metric
  end
  local entries={}
  for i,n in ipairs(state.selected) do
    if allowed(force,db,entities,n) then
      local count=array.count(state.counts[n])
      local c=array.curve(curve.read_curve(entities[n]),count)
      entries[#entries+1]={name=n,index=i,count=count,display_name={"ete.analysis-array-name",array.count_text(count),entities[n].localised_name},curve=c,constraint=constraints.prepare(c,qualities[q].level,state.mode)}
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
  p["ete-analysis-mode-note"].caption={"ete.analysis-mode-note-"..state.mode}
  graph.refresh(p["ete-analysis-graph"],entries,state.metric,q,qualities[q].level,target,state.mode)
  local results=p["ete-analysis-results"];results.clear()
  if #state.selected==0 then label(results,{"ete.analysis-empty"});return true end
  local table_=results.add{type="table",column_count=state.mode=="fill" and 6 or 7}
  table_.style.horizontal_spacing=8;table_.style.vertical_spacing=6
  local widths={design=170,thrust=72,flow=76,effectivity=70,peak=66,["peak-fill"]=76,fill=84}
  for _,k in ipairs({"design","thrust","flow","effectivity","peak","peak-fill"}) do label(table_,{"ete.analysis-col-"..k},colors[2],state.mode~="fill" and widths[k] or nil) end
  if state.mode~="fill" then label(table_,{"ete.analysis-col-fill"},colors[2],widths.fill) end
  for i,entry in ipairs(entries) do
    local c=entry.curve;local result,peak
    if c then
      if state.mode=="fill" then result=curve.evaluate(c,target/100,qualities[q].level)
      else result=constraints.solve(entry.constraint,target) end
      peak=curve.find_peak_thrust(c,qualities[q].level)
    end
    local name=label(table_,{"","[item="..entry.name.."] ",entry.display_name},colors[entry.index],state.mode=="fill" and 220 or widths.design)
    if result then
      label(table_,format(result.thrust,3));label(table_,format(result.consumption,2));label(table_,result.efficiency and format(result.efficiency*100,1).."%" or "—")
    else
      name.tooltip={c and "ete.analysis-unreachable" or "ete.sim-unavailable"};for _=1,3 do label(table_,"—") end
    end
    label(table_,peak and peak.attained and format(peak.thrust,3) or "—");label(table_,peak and peak.attained and format(peak.fill*100,1).."%" or "—")
    if state.mode~="fill" then
      local l=label(table_,result and format(result.fill*100,2).."%" or "—",not result and {1,.65,.3} or nil)
      if not result then l.tooltip={c and "ete.analysis-unreachable" or "ete.sim-unavailable"};name.caption={"",name.caption," [color=orange]![/color]"} end
    end
  end
  return true
end
function M.build(p,force,db,entities,qualities,q,previous)
  local choices=M.choices(force,db,entities);local state=M.normalize(choices,previous);state.choices=choices;p.tags=state
  p.style.vertical_spacing=8;p.style.horizontally_stretchable=true;p.style.minimal_height=400
  local help=label(p,{"ete.analysis-help"},nil,680);help.style.horizontally_squashable=true
  local grid=p.add{type="table",name="ete-analysis-designs",column_count=11};grid.style.horizontal_spacing=4;grid.style.vertical_spacing=4
  for i,n in ipairs(choices) do
    local b=grid.add{type="sprite-button",name="ete-analysis-design-"..i,style="slot_button",sprite="item/"..n,quality=q,tooltip=entities[n].localised_name}
    b.style.width=44;b.style.height=44
  end
  local quantities=p.add{type="label",caption={"ete.analysis-array-help"}};quantities.style.single_line=false;quantities.style.maximal_width=680
  local counts=p.add{type="table",name="ete-analysis-counts",column_count=2}
  counts.style.horizontal_spacing=8;counts.style.vertical_spacing=2
  for i=1,M.limit do
    local row=counts.add{type="flow",name="ete-array-slot-"..i,direction="horizontal"};row.style.horizontal_spacing=2;row.style.vertical_align="center"
    local icon=row.add{type="sprite",name="ete-array-icon",sprite="item/thruster",resize_to_sprite=false};icon.style.width=32;icon.style.height=32
    local function step_button(direction,caption)
      local b=row.add{type="button",name="ete-analysis-count-"..direction.."-"..i,caption=caption,tooltip={"ete.analysis-array-step"}}
      b.style.width=32;b.style.height=28;b.style.padding=0
    end
    step_button("minusbig","−10")
    step_button("minus","−")
    local count=row.add{type="textfield",name="ete-array-count-input-"..i,text="1",numeric=true,allow_decimal=false,allow_negative=false,lose_focus_on_confirm=true,tooltip={"ete.analysis-array-input",array.count_text(array.maximum)}}
    count.style.width=156;count.style.height=28;count.style.font_color=colors[i]
    step_button("plus","+")
    step_button("plusbig","+10")
  end
  local modes=p.add{type="flow",name="ete-analysis-modes",direction="horizontal"};modes.style.horizontal_spacing=4
  label(modes,{"ete.analysis-criterion"},colors[2],110)
  for _,m in ipairs(constraints.modes) do
    local b=modes.add{type="button",name="ete-analysis-mode-"..m,caption={"ete.analysis-mode-"..m},tooltip={"ete.analysis-mode-note-"..m},toggled=m==state.mode}
    b.style.minimal_width=140
  end
  local metrics=p.add{type="flow",name="ete-analysis-metrics",direction="horizontal"};metrics.style.horizontal_spacing=4
  label(metrics,{"ete.analysis-plot"},colors[2],110)
  for _,m in ipairs(graph.metric_buttons) do
    local b=metrics.add{type="button",name="ete-analysis-metric-"..m,caption={"ete.analysis-metric-"..m},toggled=m==state.metric}
    b.style.minimal_width=110
  end
  local plot=p.add{type="flow",name="ete-analysis-graph",direction="vertical"};plot.style.vertical_spacing=2
  local fill= p.add{type="label",name="ete-analysis-fill-label",caption={"ete.analysis-fill",state.fill}}
  fill.style.font_color=colors[2]
  local slider=p.add{type="slider",name="ete-analysis-fill",minimum_value=0,maximum_value=100,value=state.fill,value_step=1}
  slider.style.horizontally_stretchable=true
  local mode_note=p.add{type="label",name="ete-analysis-mode-note",caption={"ete.analysis-mode-note-"..state.mode}}
  mode_note.style.width=680;mode_note.style.single_line=false;mode_note.style.horizontally_squashable=true
  local results=p.add{type="flow",name="ete-analysis-results",direction="vertical"};results.style.horizontally_stretchable=true
  local note=label(p,{"ete.analysis-note"},nil,680);note.style.horizontally_squashable=true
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
  local row=grid and grid["ete-array-slot-"..i]
  if not row or not row.visible or row[e.name]~=e then return end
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
  if direction~="minus" and direction~="plus" and direction~="minusbig" and direction~="plusbig" then return false end
  local p,row,tags,n=count_row(frame,e,force,db,entities,qualities,q,i)
  if not p then return false end
  local current=array.parse_count(row["ete-array-count-input-"..i].text) or array.count((tags.counts or {})[n])
  local delta=((shift or direction=="minusbig" or direction=="plusbig") and 10 or 1)*(direction:sub(1,4)=="plus" and 1 or -1)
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
  local row=p["ete-analysis-metrics"]
  if not graph.valid_metric(m) or m==p.tags.mode or not row or row[e.name]~=e or not e.visible or not research.is_unlocked(force) or not quality_allowed(force,qualities,q) then return false end
  local tags=p.tags;tags.metric=m;p.tags=tags
  return M.refresh(p,force,db,entities,qualities,q)
end
function M.change_mode(frame,e,force,db,entities,qualities,q)
  local p=M.panel(frame);if not p then return false end
  local m=e.name:match("^ete%-analysis%-mode%-(%a+)$")
  local row=p["ete-analysis-modes"]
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
