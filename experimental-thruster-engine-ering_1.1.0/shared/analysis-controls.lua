local M={}
local function swatch(c)
  return string.format("[color=%.3f,%.3f,%.3f]━━[/color] ",c[1],c[2],c[3])
end
function M.caption(color,name)
  return {"",swatch(color),name}
end
function M.counts(parent,limit,colors,examples)
  local grid=parent.add{type="table",name="ete-analysis-counts",column_count=limit}
  grid.style.horizontal_spacing=6;grid.style.vertical_spacing=0;grid.style.horizontally_stretchable=true
  for i=1,limit do
    local example=examples and examples[i]
    local card=grid.add{type="frame",name="ete-array-slot-"..i,direction="vertical",style="inside_shallow_frame_with_padding"}
    card.style.width=172;card.style.vertical_spacing=3;card.style.padding=4;card.style.horizontally_stretchable=true
    local title=card.add{type="label",name="ete-array-name",caption=M.caption(colors[i],example and example.label or "")}
    title.style.width=160;title.style.minimal_height=22;title.style.single_line=false;title.style.font_color={.92,.92,.92};title.style.horizontal_align="center"
    local row=card.add{type="flow",name="ete-array-controls",direction="horizontal"};row.style.horizontal_spacing=2;row.style.vertical_align="center";row.style.horizontal_align="center";row.style.horizontally_stretchable=true
    local icon=row.add{type="sprite",name="ete-array-icon",sprite="item/"..(example and example.name or "thruster"),resize_to_sprite=false};icon.style.width=20;icon.style.height=20
    local function step(direction,caption)
      local b=row.add{type="button",name="ete-analysis-count-"..direction.."-"..i,caption=caption,tooltip={"ete.analysis-array-"..direction}}
      b.style.width=24;b.style.height=28;b.style.padding=0
    end
    step("minus","−")
    local count=row.add{type="textfield",name="ete-array-count-input-"..i,text=example and example.count or "1",numeric=true,allow_decimal=false,allow_negative=false,lose_focus_on_confirm=true,tooltip={"ete.analysis-array-edit"}}
    count.style.width=78;count.style.height=28;count.style.font="default-bold";count.style.font_color={.08,.08,.08};count.style.horizontal_align="center"
    step("plus","+")
  end
  return grid
end
function M.modes(parent,mode,metric,modes,metrics,color)
  local function line(name,heading,values,prefix,selected,width)
    local row=parent.add{type="flow",name=name,direction="horizontal"};row.style.horizontal_spacing=4
    local caption=row.add{type="label",caption={heading}};caption.style.width=110;caption.style.single_line=false;caption.style.font_color=color
    for _,m in ipairs(values) do
      local args={type="button",name=prefix..m,caption={prefix=="ete-analysis-mode-" and "ete.analysis-mode-"..m or "ete.analysis-metric-"..m},toggled=m==selected}
      if prefix=="ete-analysis-mode-" then args.tooltip={"ete.analysis-mode-note-"..m} end
      local b=row.add(args);b.style.minimal_width=width
      if prefix=="ete-analysis-metric-" then b.visible=m~=mode end
    end
  end
  line("ete-analysis-modes","ete.analysis-criterion",modes,"ete-analysis-mode-",mode,140)
  line("ete-analysis-metrics","ete.analysis-plot",metrics,"ete-analysis-metric-",metric,110)
end
return M
