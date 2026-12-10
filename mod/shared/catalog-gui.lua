-- Shared catalog view. No storage, force, or game globals in the renderer.
-- The prototype stage also uses this renderer to emit a self-contained GUI
-- demonstration, because SimulationDefinition.init does not support require.
local M={name="ete-design-catalog"}
local components=require("shared.performance").components
local variant_name=require("shared.loadout").variant_name
local COLORS = {
  muted={0.65,0.70,0.73}, green={0.60,0.86,0.50}, red={1,0.42,0.35},
  amber={0.95,0.77,0.42}, blue={0.55,0.76,0.86},
  vulcanus={0.93,0.61,0.28}, fulgora={0.85,0.55,0.80},
  gleba={0.62,0.79,0.40}, aquilo={0.44,0.80,0.93}, promethium={0.91,0.35,0.44}
}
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

-- Stable row-major family layout, shared by live and demonstration views.
function M.families(exists)
  local families,keys={},{}
  local layout={{2,4},{1,2},{3},{3,4},{1,3},{1},{1,4},{4},{},{2,3},{2}}
  for _,indices in ipairs(layout) do
    local modules={}
    for _,index in ipairs(indices) do modules[#modules+1]=components[index].key end
    table.sort(modules)
    local family=variant_name(modules,false)
    local standard=#modules>0 and family or nil
    local resonant=variant_name(modules,true)
    if standard and not exists(standard) then standard=nil end
    if not exists(resonant) then resonant=nil end
    if standard or resonant then
      families[family]={modules=modules,standard=standard,resonant=resonant}
      keys[#keys+1]=family
    end
  end
  return families,keys
end

-- Leave room for window chrome, quality controls, tabs and fixed footer.
function M.viewport(resolution,scale)
  local res=resolution or {width=1920,height=1080}
  scale=type(scale)=="number" and scale>0 and scale or 1
  return math.max(120,math.min(720,math.floor(res.width/scale)-64)),math.max(80,math.floor(res.height/scale)-200)
end
function M.fit(frame,resolution,scale)
  if not (frame and frame.valid) then return end
  local tabs=frame["ete-catalog-tabs"]
  if not (tabs and tabs.valid and tabs["ete-catalog-analysis-scroll"]) then return end
  local w,h=M.viewport(resolution,scale)
  frame.style.minimal_width=w+24
  for _,name in ipairs({"ete-catalog-construction-scroll","ete-catalog-analysis-scroll"}) do
    local pane=tabs[name]
    pane.style.width=w;pane.style.maximal_height=h
  end
  if frame["ete-catalog-quality-label"] then frame["ete-catalog-quality-label"].style.maximal_width=w end
end
local function scroll_tab(tabs,caption,kind)
  local tab=tabs.add{type="tab",caption={caption}}
  local scroll=tabs.add{type="scroll-pane",name="ete-catalog-"..kind.."-scroll",horizontal_scroll_policy="auto",vertical_scroll_policy="auto"}
  scroll.style.horizontally_squashable=true;scroll.style.vertically_squashable=true
  local content=scroll.add{type="flow",name="ete-catalog-"..kind,direction="vertical"}
  tabs.add_tab(tab,scroll)
  return content
end

function M.build(root,opts)
  local qualities,selected=opts.qualities,opts.selected
  local families,keys=opts.families,opts.keys
  local designs=opts.designs
  local frame = root.add{type="frame",name=M.name,direction="vertical",caption={"ete.catalog-title"}}
  frame.auto_center=true
  frame.style.minimal_width=720
  if not opts.analysis then label(frame,nil,{"ete.catalog-help"},690,COLORS.muted) end
  frame.tags={quality=selected}
  local qrow=frame.add{type="flow",name="ete-catalog-qualities",direction="horizontal"}
  qrow.style.vertical_align="center"; qrow.style.horizontal_align="center"; qrow.style.horizontally_stretchable=true
  for _,q in ipairs(qualities) do
    local button=qrow.add{type="sprite-button",name="ete-catalog-quality-button-"..q.name,sprite="quality/"..q.name,
      style="slot_button",toggled=q.name==selected,tooltip=q.label,tags={quality=q.name}}
    button.style.width=opts.demo and 28 or 36; button.style.height=opts.demo and 28 or 36
    if opts.demo then button.enabled=false end
  end
  label(frame,"ete-catalog-quality-label",{"ete.catalog-selected-quality",opts.quality_caption(selected)},690,COLORS.blue)
  -- Keep the isolated Tips and Tricks demo on the original renderer path.
  local construction=frame
  local tabs
  if opts.analysis then
    tabs=frame.add{type="tabbed-pane",name="ete-catalog-tabs"}
    tabs.style.horizontally_stretchable=true
    construction=scroll_tab(tabs,"ete.catalog-tab-construction","construction")
  end
  if tabs then label(construction,nil,{"ete.catalog-help"},690,COLORS.muted) end
  local total,discovered=0,0
  for _,family in ipairs(keys) do
    for _,kind in ipairs({"standard","resonant"}) do
      local name=families[family][kind]
      if name then total=total+1; if designs[name] then discovered=discovered+1 end end
    end
  end
  -- Natural-size grid: no scroll pane, no capped container or card height.
  local body=construction.add{type="table",column_count=3}
  body.style.horizontal_spacing=6; body.style.vertical_spacing=4

  if #keys==0 then
    label(body,nil,{"ete.catalog-empty"},660,COLORS.muted)
  else
    for _,family in ipairs(keys) do
      local panel=body.add{type="frame",direction="vertical",style="inside_shallow_frame"}
      panel.style.width=228; panel.style.minimal_height=opts.demo and 88 or 120; panel.style.padding=4
      panel.style.vertically_stretchable=true
      local content=panel.add{type="flow",direction="vertical"}
      content.style.vertical_spacing=1; content.style.horizontally_stretchable=true

      local family_data=families[family]
      local title_name=(family_data.standard and designs[family_data.standard] and family_data.standard) or (family_data.resonant and designs[family_data.resonant] and family_data.resonant)
      local title_caption=title_name and opts.entity_name(family_data.standard or title_name) or {"ete.catalog-unknown-family"}
      local title=label(content,nil,title_caption,218,COLORS.text)
      title.style.horizontal_align="center"; title.style.minimal_height=opts.demo and 20 or 34; title.style.width=216

      local row=content.add{type="flow",direction="horizontal"}
      row.style.horizontal_align="center"; row.style.vertical_align="center"; row.style.horizontal_spacing=6; row.style.horizontally_stretchable=true
      local has_standard=families[family].standard ~= nil
      local has_resonant=families[family].resonant ~= nil
      local kinds
      if has_standard and has_resonant then
        kinds={"standard","resonant"}
      elseif has_standard then
        kinds={"standard"}
      else
        kinds={"resonant"}
      end
      for _,kind in ipairs(kinds) do
        local slot=row.add{type="flow",direction="vertical"}
        slot.style.width=(#kinds==1) and 208 or 104
        slot.style.horizontal_align="center"; slot.style.vertical_align="center"; slot.style.vertical_spacing=1
        local name=families[family][kind]
        local d=designs[name]
        local prom=kind=="resonant"
        local locked,tooltip=opts.slot_info(name,family_data.modules,prom,d)
        local caption_key=prom and {"ete.catalog-resonant"} or {"ete.catalog-standard"}
        local args={type="sprite-button",name="ete-catalog-icon",style="slot_button",tags=d and {design=name} or {},tooltip=tooltip}
        if d then args.sprite="item/"..name; args.quality=selected end
        local icon=slot.add(args)
        icon.style.width=opts.demo and 28 or 36; icon.style.height=opts.demo and 28 or 36; icon.enabled=d~=nil and not locked
        local cap=label(slot,nil,caption_key,104,prom and COLORS.promethium or COLORS.blue)
        cap.style.horizontal_align="center"
        local status=label(slot,nil,locked and {"ete.catalog-research-locked"} or d and {"ete.catalog-known"} or {"ete.catalog-undiscovered"},104,locked and COLORS.muted or d and COLORS.green or COLORS.amber)
        status.style.horizontal_align="center"
      end
    end
    local summary=body.add{type="frame",direction="vertical",style="inside_shallow_frame"}
    summary.style.width=228; summary.style.minimal_height=opts.demo and 88 or 120; summary.style.padding=4
    summary.style.vertically_stretchable=true
    local summary_content=summary.add{type="flow",direction="vertical"}
    summary_content.style.vertical_spacing=3; summary_content.style.horizontally_stretchable=true
    label(summary_content,nil,{"ete.catalog-summary"},218,COLORS.blue)
    label(summary_content,nil,{"ete.catalog-discovered-count",discovered,total},218,COLORS.text)
    label(summary_content,nil,{"ete.catalog-summary-hint"},218,COLORS.muted)
  end

  if tabs then
    local analysis=scroll_tab(tabs,"ete.catalog-tab-analysis","analysis")
    opts.analysis(analysis)
    tabs.selected_tab_index=opts.tab_index==2 and 2 or 1
  end
  local footer=frame.add{type="flow",direction="horizontal"}
  local refresh=footer.add{type="button",name="ete-catalog-refresh",caption={"ete.catalog-refresh"}}
  if opts.demo then refresh.enabled=false end
  local close=footer.add{type="button",name="ete-catalog-close",caption={"ete.close"}}
  if opts.demo then close.enabled=false end
  if tabs then M.fit(frame,opts.resolution,opts.display_scale) end
  return frame
end

-- Only used in data stage. Record the shared renderer's GUI operations as
-- ordinary Lua source; no runtime mod scripts, require, remote or storage
-- are needed in the isolated native Tips and Tricks simulation.
local function literal(value)
  local t=type(value)
  if t=="string" then return string.format("%q",value) end
  if t=="number" or t=="boolean" then return tostring(value) end
  if t=="nil" then return "nil" end
  assert(t=="table", "Unsupported catalog simulation value: "..t)
  local keys={}
  for k in pairs(value) do keys[#keys+1]=k end
  table.sort(keys,function(a,b)
    if type(a)==type(b) then return a<b end
    return type(a)<type(b)
  end)
  local out={"{"}
  for _,k in ipairs(keys) do
    out[#out+1]="["..literal(k).."]="..literal(value[k])..","
  end
  out[#out+1]="}"
  return table.concat(out)
end

function M.record_simulation(build)
  local lines={[[
local player=game.simulation.create_test_player{name="ETE"}
game.simulation.camera_player=player
game.simulation.camera_position={0,0}
game.simulation.hide_cursor=true
local widgets={player.gui.screen}
]]}
  local count=1
  local function record(index)
    local path="widgets["..index.."]"
    local style=setmetatable({}, {__newindex=function(_,k,v)
      lines[#lines+1]=path..".style["..literal(k).."]="..literal(v)
    end})
    return setmetatable({style=style,add=function(args)
      count=count+1
      lines[#lines+1]="widgets["..count.."]="..path..".add("..literal(args)..")"
      return record(count)
    end}, {__newindex=function(_,k,v)
      lines[#lines+1]=path.."["..literal(k).."]="..literal(v)
    end})
  end
  build(record(1))
  return table.concat(lines,"\n")
end

function M.simulation_init(exists)
  local families,keys=M.families(exists)
  return M.record_simulation(function(root)
  M.build(root,{
    demo=true, families=families, keys=keys, designs={}, selected="normal",
    qualities={{name="normal",label={"quality-name.normal"}}},
    quality_caption=function(q) return {"", "[img=quality/"..q.."] ", {"quality-name."..q}} end,
    entity_name=function() error("Demo must not reveal a model name") end,
    slot_info=function() return true,{"ete.catalog-undiscovered-hint"} end
  })
  end)
end
return M
