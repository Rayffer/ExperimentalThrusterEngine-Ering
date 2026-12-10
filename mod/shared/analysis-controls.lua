local M={width=720, icon_size=40, icon_gap=5, card_gap=6}
function M.columns(width) return math.max(1,math.floor((width+M.icon_gap)/(M.icon_size+M.icon_gap))) end
function M.slot_width(limit)
  return math.floor((M.width-M.card_gap*(limit-1))/limit)
end
function M.counts_content_width(limit)
  return M.slot_width(limit)*limit + M.card_gap*(limit-1)
end
function M.group_width(limit)
  return M.slot_width(limit)*2 + M.card_gap
end
local function swatch(c)
  return string.format("[color=%.3f,%.3f,%.3f]━━[/color] ",c[1],c[2],c[3])
end
function M.caption(color,name)
  return {"",swatch(color),name}
end
function M.counts(parent,limit,colors,examples)
  local slot_width=M.slot_width(limit)
  local grid=parent.add{type="table",name="ete-analysis-counts",column_count=limit}
  grid.style.horizontal_spacing=M.card_gap;grid.style.vertical_spacing=0;grid.style.width=M.counts_content_width(limit)
  for i=1,limit do
    local example=examples and examples[i]
    local card=grid.add{type="frame",name="ete-array-slot-"..i,direction="vertical",style="inside_shallow_frame_with_padding"}
    card.style.width=slot_width;card.style.padding={6,6,6,6}
    local title=card.add{type="label",name="ete-array-name",caption=M.caption(colors[i],example and example.label or "")}
    title.style.width=slot_width-16;title.style.minimal_height=32;title.style.single_line=false;title.style.font_color={.92,.92,.92};title.style.horizontal_align="center"
    local row=card.add{type="flow",name="ete-array-controls",direction="horizontal"};row.style.horizontal_spacing=2;row.style.top_margin=3;row.style.bottom_margin=4;row.style.vertical_align="center";row.style.horizontal_align="center";row.style.horizontally_stretchable=true
    local icon=row.add{type="sprite",name="ete-array-icon",sprite="item/"..(example and example.name or "thruster"),resize_to_sprite=false};icon.style.width=20;icon.style.height=20
    local function step(direction,caption)
      local b=row.add{type="button",name="ete-analysis-count-"..direction.."-"..i,caption=caption,tooltip={"ete.analysis-array-"..direction}}
      b.style.width=24;b.style.height=28;b.style.padding=0
    end
    step("minus","−")
    local count=row.add{type="textfield",name="ete-array-count-input-"..i,text=example and example.count or "1",numeric=true,allow_decimal=false,allow_negative=false,lose_focus_on_confirm=true,tooltip={"ete.analysis-array-edit"}}
    count.style.width=74;count.style.height=28;count.style.font="default-bold";count.style.font_color={.08,.08,.08};count.style.horizontal_align="center"
    step("plus","+")
  end
  return grid
end
-- Two equal, visually separate groups, each with a centered heading and
-- three active buttons. Keep the event names unchanged.
function M.mode_row(parent,kind)
  local groups=parent["ete-analysis-groups"]
  local box=groups and groups["ete-analysis-group-"..kind]
  return box and box["ete-analysis-"..kind] or nil
end
function M.modes(parent,mode,metric,modes,metrics,color)
  local groups=parent.add{type="flow",name="ete-analysis-groups",direction="horizontal"}
  groups.style.horizontal_spacing=M.card_gap;groups.style.width=M.counts_content_width(4)
  local function line(kind,heading,values,prefix,selected)
    local width=M.group_width(4)
    local inner=width-14
    local box=groups.add{type="frame",name="ete-analysis-group-"..kind,direction="vertical",style="inside_shallow_frame_with_padding"}
    box.style.width=width;box.style.padding=5
    local caption=box.add{type="label",caption={heading}}
    caption.style.width=inner;caption.style.horizontal_align="center";caption.style.single_line=false;caption.style.font_color=color
    local row=box.add{type="flow",name="ete-analysis-"..kind,direction="horizontal"}
    row.style.horizontal_spacing=4;row.style.horizontal_align="center";row.style.width=inner;row.style.top_margin=3
    for _,m in ipairs(values) do
      local args={type="button",name=prefix..m,caption={prefix=="ete-analysis-mode-" and "ete.analysis-mode-"..m or "ete.analysis-metric-"..m},toggled=m==selected}
      if prefix=="ete-analysis-mode-" then args.tooltip={"ete.analysis-mode-note-"..m} end
      local btn=row.add(args);btn.style.width=110;btn.style.height=28;btn.style.padding=2
      if prefix=="ete-analysis-metric-" then btn.visible=m~=mode end
    end
  end
  line("modes","ete.analysis-criterion",modes,"ete-analysis-mode-",mode)
  line("metrics","ete.analysis-plot",metrics,"ete-analysis-metric-",metric)
end
return M
