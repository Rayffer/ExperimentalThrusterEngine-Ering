-- E04. A bounded, event-driven GUI plot. No surfaces, render objects, or ticks.
-- Each of the 101 columns consists of run-length-encoded solid colour strips.
-- The fill marker changes only two columns, not the sampled graph.
local curve=require("shared.performance-curve")
local M={columns=101,column_width=5,height=144,top=8,bottom=136}
M.colors={{199/255,209/255,219/255},{102/255,191/255,250/255},{242/255,161/255,71/255},{219/255,120/255,184/255}}
M.metrics={"thrust","consumption","efficiency"}
local prefix="ete-analysis-plot-"
function M.valid_metric(metric)
  for _,m in ipairs(M.metrics) do if m==metric then return true end end
  return false
end
local function finite(n) return type(n)=="number" and n==n and n~=math.huge and n~=-math.huge end
local function value(p,metric)
  if not p then return nil end
  local v=p[metric]
  if metric=="efficiency" and v then v=v*100 end
  if finite(v) and v>=0 then return v end
end
local function ceiling(v)
  if not finite(v) or v<=0 then return 1 end
  local power=10^math.floor(math.log(v)/math.log(10))
  if not finite(power) or power==0 then return v end
  for _,n in ipairs({1,2,2.5,5,10}) do
    local cap=power*n
    if finite(cap) and cap>=v then return cap end
  end
  return v
end
local function pixel(v,cap)
  return math.max(M.top,math.min(M.bottom,math.floor(M.bottom-(v/cap)*(M.bottom-M.top)+.5)))
end
-- Entries include their selected-list index even if a prototype is unsupported.
-- No fallback invented for a missing curve. Exact sampled breakpoints/peak
-- determine scale and are also rasterized; the off point is never joined to
-- the positive-fill line (effectivity at zero is undefined).
function M.model(entries,metric,level)
  assert(M.valid_metric(metric))
  local samples,cap,count={},0,0
  for _,entry in ipairs(entries) do
    local points=entry.curve and curve.sample(entry.curve,100,level)
    if points then
      local values={}
      for _,p in ipairs(points) do
        local v=value(p,metric)
        if v~=nil then
          cap=math.max(cap,v)
          values[#values+1]={fill=p.fill,value=v}
        end
      end
      if #values>0 then samples[#samples+1]={index=entry.index,values=values};count=count+1 end
    end
  end
  cap=ceiling(cap)
  local cells={}
  for x=0,100 do cells[x+1]={} end
  local function paint(x,y,index)
    if x<0 or x>100 or y<1 or y>M.height then return end
    local cell=cells[x+1];local row=cell[y] or {};cell[y]=row;row[index]=true
  end
  local function stroke(x,y,index)
    paint(x,y,index);paint(x,y+1,index)
  end
  for _,series in ipairs(samples) do
    local lastx,lasty
    for _,p in ipairs(series.values) do
      -- Keep the first positive sample in a separate column from the off point.
      local x=p.fill==0 and 0 or math.max(1,math.min(100,math.floor(p.fill*100+.5)))
      local y=pixel(p.value,cap)
      if lastx and lastx>0 and x>=lastx then
        -- Rasterise connecting segments, including vertical sub-percent steps.
        if x==lastx then
          for j=math.min(lasty,y),math.max(lasty,y) do stroke(x,j,series.index) end
        else
          for col=lastx+1,x do
            local t=(col-lastx)/(x-lastx)
            local py=math.floor(lasty+(y-lasty)*t+.5)
            local prev=math.floor(lasty+(y-lasty)*(t-1/(x-lastx))+.5)
            for j=math.min(py,prev),math.max(py,prev) do stroke(col,j,series.index) end
          end
        end
      else stroke(x,y,series.index) end
      lastx,lasty=x,y
    end
  end
  local columns={}
  for x=0,100 do
    local runs={};local previous,length
    for y=1,M.height do
      local row=cells[x+1][y];local color
      if row then
        local indices={};for i=1,4 do if row[i] then indices[#indices+1]=i end end
        -- Coincident lines alternate colours instead of hiding one another.
        color="series-"..indices[(x%#indices)+1]
      elseif y>=M.top and y<=M.bottom and ((y-M.top)%32==0 or x%25==0) then color="grid"
      else color="background" end
      if color==previous then length=length+1 else
        if previous then runs[#runs+1]=previous;runs[#runs+1]=length end
        previous,length=color,1
      end
    end
    runs[#runs+1]=previous;runs[#runs+1]=length;columns[x+1]=runs
  end
  return {cap=cap,columns=columns,count=count}
end
local function flow(parent,name,direction)
  local e=parent.add{type="flow",name=name,direction=direction}
  -- Factorio 2.1 assigns distinct style types to directional flows.
  if direction=="horizontal" then
    e.style.horizontal_spacing=0
  elseif direction=="vertical" then
    e.style.vertical_spacing=0
  end
  e.style.margin=0;e.style.padding=0
  return e
end
local function spacer(parent,w,h)
  local e=parent.add{type="empty-widget"};e.style.width=w;e.style.height=h;e.style.margin=0;e.style.padding=0;return e
end
local function strip(parent,color,w,h)
  local e=parent.add{type="sprite",sprite=prefix..color,resize_to_sprite=false}
  e.style.stretch_image_to_widget_size=true;e.style.padding=0;e.style.margin=0
  e.style.width=w;e.style.height=h;return e
end
local function column_render(col,marked)
  local runs=col.tags.runs
  col.clear()
  for i=1,#runs,2 do
    local color=runs[i]
    if marked and (color=="background" or color=="grid") then color="cursor" end
    strip(col,color,M.column_width,runs[i+1])
  end
end
local function axis_label(parent,text,w,h,align)
  local e=parent.add{type="label",caption=text};e.style.width=w;e.style.height=h
  e.style.horizontal_align=align;e.style.vertical_align="center";e.style.font_color={.68,.74,.78};e.style.margin=0;e.style.padding=0
  return e
end
local function axis_number(n)
  if n==0 then return "0" end
  if n<.01 or n>=10000 then return string.format("%.2g",n) end
  return (string.format("%.2f",n):gsub("0+$",""):gsub("%.$",""))
end
local function signature(entries,metric,q,level)
  local parts={metric,q,tostring(level)}
  for _,e in ipairs(entries) do
    parts[#parts+1]=e.name;parts[#parts+1]=tostring(e.index)
    if e.curve then
      for _,k in ipairs({"min","max"}) do for _,f in ipairs({"fluid_volume","fluid_usage","effectivity"}) do
        parts[#parts+1]=string.format("%.17g",e.curve[k][f])
      end end
    else parts[#parts+1]="unsupported" end
  end
  return table.concat(parts,"|")
end
function M.refresh(chart,entries,metric,q,level,fill)
  local key=signature(entries,metric,q,level)
  local tags=chart.tags
  if tags.signature==key then
    local plot=chart["ete-plot-body"] and chart["ete-plot-body"]["ete-plot-columns"]
    if tags.fill~=fill and plot then
      local old=plot["ete-plot-col-"..tags.fill];local new=plot["ete-plot-col-"..fill]
      if old and new then column_render(old,false);column_render(new,true) end
    end
    tags.fill=fill;chart.tags=tags;return
  end
  chart.clear();chart.tags={signature=key,fill=fill}
  local model=M.model(entries,metric,level)
  if model.count==0 then
    if #entries>0 then chart.add{type="label",caption={"ete.analysis-graph-unavailable"}} end
    return
  end
  local heading=chart.add{type="label",caption={"ete.analysis-graph-axis-"..metric}}
  heading.style.font_color=M.colors[2]
  local body=flow(chart,"ete-plot-body","horizontal");body.style.horizontal_spacing=6
  local axis=flow(body,"ete-plot-y","vertical")
  for i=0,4 do
    if i>0 then spacer(axis,54,16) end
    axis_label(axis,axis_number(model.cap*(4-i)/4),54,16,"right")
  end
  local plot=flow(body,"ete-plot-columns","horizontal")
  for i,runs in ipairs(model.columns) do
    local col=flow(plot,"ete-plot-col-"..(i-1),"vertical")
    col.tags={runs=runs};column_render(col,i-1==fill)
  end
  local xrow=flow(chart,"ete-plot-x","horizontal");spacer(xrow,60,16)
  axis_label(xrow,"0%",25,16,"left");spacer(xrow,77,16)
  for _,v in ipairs({25,50,75}) do
    axis_label(xrow,v.."%",51,16,"center")
    spacer(xrow,v==75 and 60 or 74,16)
  end
  -- Plot width 505: 25 + 77 + (51+74)*2 + 51 + 60 + 42 = 505.
  axis_label(xrow,"100%",42,16,"right")
end
return M
