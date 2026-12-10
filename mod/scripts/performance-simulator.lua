-- Catalog analysis: read-only gameplay; graph owns its rendering state.
local curve=require("shared.performance-curve")
local research=require("shared.research")
local visibility=require("scripts.design-visibility")
local catalog=require("shared.catalog-gui")
local graph=require("scripts.analysis-graph")
local M={name="ete-catalog-analysis",limit=4,layout=3}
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
  local state={selected={},fill=50,metric="thrust",layout=M.layout}
  if previous and graph.valid_metric(previous.metric) then state.metric=previous.metric end
  if previous and type(previous.fill)=="number" and previous.fill==previous.fill then state.fill=math.floor(math.max(0,math.min(100,previous.fill))+.5) end
  local initial=previous and previous.selected or {"thruster",choices[2]}
  if type(initial)=="table" then
    for _,n in ipairs(initial) do
      if #state.selected<M.limit and contains(choices,n) and not contains(state.selected,n) then state.selected[#state.selected+1]=n end
    end
  end
  return state
end
function M.evaluate(force,db,entities,qualities,name,q,fill)
  if not allowed(force,db,entities,name) or not quality_allowed(force,qualities,q) then return nil,"unavailable" end
  local c,err=curve.read_curve(entities[name]);if not c then return nil,err end
  local result,why=curve.evaluate(c,fill/100,qualities[q].level)
  if not result then return nil,why end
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
local function format(n,decimals) return n and string.format("%."..decimals.."f",n) or "—" end
function M.refresh(p,force,db,entities,qualities,q)
  if not (p and p.valid and research.is_unlocked(force) and quality_allowed(force,qualities,q)) then return false end
  if not (p["ete-analysis-graph"] and p["ete-analysis-metrics"]) then return false end
  local choices=M.choices(force,db,entities)
  local tags=p.tags
  if tags.layout~=M.layout then return false end
  -- A changed authorization set must not leave stale design names/buttons visible.
  if #choices~=#tags.choices then return false end
  for i,n in ipairs(choices) do if tags.choices[i]~=n then return false end end
  local state=M.normalize(choices,tags)
  state.choices=choices;p.tags=state
  local buttons=p["ete-analysis-designs"]
  for i,n in ipairs(choices) do
    local b=buttons["ete-analysis-design-"..i]
    local selected=contains(state.selected,n)
    b.toggled=selected~=nil;b.enabled=selected~=nil or #state.selected<M.limit;b.quality=q
  end
  p["ete-analysis-fill-label"].caption={"ete.analysis-fill",state.fill}
  local metrics=p["ete-analysis-metrics"]
  for _,m in ipairs(graph.metrics) do metrics["ete-analysis-metric-"..m].toggled=m==state.metric end
  local entries={}
  for i,n in ipairs(state.selected) do
    if allowed(force,db,entities,n) then entries[#entries+1]={name=n,index=i,display_name=entities[n].localised_name,curve=curve.read_curve(entities[n])} end
  end
  graph.refresh(p["ete-analysis-graph"],entries,state.metric,q,qualities[q].level,state.fill)
  local results=p["ete-analysis-results"];results.clear()
  if #state.selected==0 then label(results,{"ete.analysis-empty"});return true end
  local table_=results.add{type="table",column_count=6}
  table_.style.horizontal_spacing=8;table_.style.vertical_spacing=6
  for _,k in ipairs({"design","thrust","flow","effectivity","peak","peak-fill"}) do label(table_,{"ete.analysis-col-"..k},colors[2]) end
  for i,n in ipairs(state.selected) do
    local result,peak=M.evaluate(force,db,entities,qualities,n,q,state.fill)
    local name=label(table_,{"","[item="..n.."] ",entities[n].localised_name},colors[i],220)
    if result then
      label(table_,format(result.thrust,3));label(table_,format(result.consumption,2));label(table_,result.efficiency and format(result.efficiency*100,1).."%" or "—")
      label(table_,peak and peak.attained and format(peak.thrust,3) or "—");label(table_,peak and peak.attained and format(peak.fill*100,1).."%" or "—")
    else
      name.tooltip={"ete.sim-unavailable"};for _=1,5 do label(table_,"—") end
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
  local metrics=p.add{type="flow",name="ete-analysis-metrics",direction="horizontal"};metrics.style.horizontal_spacing=4
  for _,m in ipairs(graph.metrics) do
    local b=metrics.add{type="button",name="ete-analysis-metric-"..m,caption={"ete.analysis-metric-"..m},toggled=m==state.metric}
    b.style.minimal_width=110
  end
  local plot=p.add{type="flow",name="ete-analysis-graph",direction="vertical"};plot.style.vertical_spacing=2
  local fill= p.add{type="label",name="ete-analysis-fill-label",caption={"ete.analysis-fill",state.fill}}
  fill.style.font_color=colors[2]
  local slider=p.add{type="slider",name="ete-analysis-fill",minimum_value=0,maximum_value=100,value=state.fill,value_step=1}
  slider.style.horizontally_stretchable=true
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
function M.change_metric(frame,e,force,db,entities,qualities,q)
  local p=M.panel(frame);if not p then return false end
  local m=e.name:match("^ete%-analysis%-metric%-(%a+)$")
  local row=p["ete-analysis-metrics"]
  if not graph.valid_metric(m) or not row or row[e.name]~=e or not research.is_unlocked(force) or not quality_allowed(force,qualities,q) then return false end
  local tags=p.tags;tags.metric=m;p.tags=tags
  return M.refresh(p,force,db,entities,qualities,q)
end
function M.change_fill(frame,e,force,db,entities,qualities,q)
  local p=M.panel(frame);if not p or p["ete-analysis-fill"]~=e then return false end
  if not research.is_unlocked(force) or not quality_allowed(force,qualities,q) then return false end
  local tags=p.tags;tags.fill=e.slider_value;p.tags=tags
  return M.refresh(p,force,db,entities,qualities,q)
end
return M
