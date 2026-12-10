-- E04c: native world rendering viewed through a GUI camera. A single bounded
-- laboratory surface is shared; every object belongs to one player only.
-- No rendering in on_tick, no new entities, no gameplay surface writes.
local curve=require("shared.performance-curve")
local bitmap=require("scripts.graph-bitmap")
local M={width=672,height=256,intervals=200,surface_name="ete-propulsion-analysis-render-v1"}
M.colors={{199/255,209/255,219/255},{102/255,191/255,250/255},{242/255,161/255,71/255},{219/255,120/255,184/255}}
M.metrics={"thrust","consumption","efficiency"}
M.bounds={left=64,right=650,top=18,bottom=222}
local bg={23/255,27/255,30/255,1}
local grid={53/255,63/255,70/255,1}
local axis={.42,.49,.53,1}
local ink={.77,.82,.85,1}
local center={x=16,y=16}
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
-- Choose round tick steps, with a tighter ceiling than rounding the whole
-- range to a power of ten. Both the labels and raster use these exact ticks.
local function scale(v)
  if not finite(v) or v<=0 then return 1,4 end
  local target=v/5
  local power=10^math.floor(math.log(target)/math.log(10))
  if not finite(power) or power==0 then return v,4 end
  for _,n in ipairs({1,2,2.5,5,10}) do
    local step=power*n
    if step>=target then
      local divisions=math.max(2,math.ceil(v/step))
      local cap=step*divisions
      if finite(cap) and cap>=v then return cap,divisions end
    end
  end
  return v,4
end
-- Logical pixel coordinates; never quantize a curve to raster columns.
function M.xy(fill,v,cap)
  local b=M.bounds
  return b.left+fill*(b.right-b.left), b.bottom-v/cap*(b.bottom-b.top)
end
local function pos(x,y)
  return {x=center.x+(x-M.width/2)/32,y=center.y+(y-M.height/2)/32}
end
function M.model(entries,metric,level)
  assert(M.valid_metric(metric))
  local series,cap={},0
  for _,entry in ipairs(entries) do
    local points=entry.curve and curve.sample(entry.curve,M.intervals,level)
    if points then
      local values={}
      -- Sample the positive-side limit independently of the stopped point.
      local first=curve.evaluate(entry.curve,1e-12,level)
      local v=value(first,metric)
      if v~=nil then values[#values+1]={fill=0,value=v};cap=math.max(cap,v) end
      local off=value(points[1],metric)
      if off~=nil then cap=math.max(cap,off) end
      for _,p in ipairs(points) do
        if p.fill>0 then
          local v=value(p,metric)
          if v~=nil then values[#values+1]={fill=p.fill,value=v};cap=math.max(cap,v) end
        end
      end
      if #values>0 then series[#series+1]={index=entry.index,values=values,off=off} end
    end
  end
  local divisions;cap,divisions=scale(cap)
  return {cap=cap,divisions=divisions,series=series,count=#series}
end
local function axis_number(n)
  if n==0 then return "0" end
  if n<.1 or n>=10000 then return string.format("%.4g",n) end
  return (string.format("%.3f",n):gsub("0+$",""):gsub("%.$",""))
end
local function signature(entries,metric,q,level)
  local parts={"E04c-v1",metric,q,tostring(level)}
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
local function objects()
  storage.ete_analysis_render=storage.ete_analysis_render or {}
  return storage.ete_analysis_render
end
local function destroy(list)
  for _,o in ipairs(list or {}) do if o.valid then o.destroy() end end
end
function M.release(index)
  local state=storage.ete_analysis_render and storage.ete_analysis_render[index]
  if state then destroy(state.static);destroy(state.marker);storage.ete_analysis_render[index]=nil end
end
function M.reset()
  for index in pairs(storage.ete_analysis_render or {}) do M.release(index) end
end
function M.hide_surface(force)
  local s=game.surfaces and game.surfaces[M.surface_name]
  if s and s.valid then force.set_surface_hidden(s,true) end
end
local function surface()
  local s=game.surfaces[M.surface_name]
  if not s then
    s=game.create_surface(M.surface_name,{width=64,height=64})
    s.generate_with_lab_tiles=true;s.always_day=true
    for _,force in pairs(game.forces) do force.set_surface_hidden(s,true) end
  end
  if not s.is_chunk_generated({0,0}) then
    s.request_to_generate_chunks(center,0);s.force_generate_chunk_requests()
  end
  return s
end
local function zoom(index)
  local p=game.get_player(index)
  -- 2.1 high-DPI camera scaling; the density property is optional on early builds.
  local ok,density=pcall(function() return p.display_density_scale end)
  return (p.display_scale or 1)/(ok and type(density)=="number" and density>0 and density or 1)
end
function M.update_zoom(chart)
  local camera=chart and chart.valid and chart["ete-plot-camera"]
  if camera and camera.valid then camera.zoom=zoom(chart.player_index) end
end
local function draw(ctx,list,kind,args)
  args.surface=ctx.surface;args.players={ctx.index};args.render_mode="game"
  local object=rendering[kind](args);list[#list+1]=object
  return object
end
local function line(ctx,list,x1,y1,x2,y2,color,width,dashed)
  if x1==x2 and y1==y2 then return end
  local args={from=pos(x1,y1),to=pos(x2,y2),color=color,width=width}
  if dashed then args.dash_length=5/32;args.gap_length=4/32 end
  draw(ctx,list,"draw_line",args)
end
local function circle(ctx,list,x,y,r,color)
  draw(ctx,list,"draw_circle",{target=pos(x,y),radius=r/32,color=color,filled=true})
end
local function text(ctx,list,x,y,caption,align,color)
  draw(ctx,list,"draw_text",{target=pos(x,y),text=caption,color=color or ink,alignment=align,vertical_alignment="middle",scale=.85,scale_with_zoom=false})
end
-- Group exact overlapping segments so coincident curves alternate colours.
local function segments_for(model)
  local segments,order={},{}
  for _,s in ipairs(model.series) do
    for i=2,#s.values do
      local a,c=s.values[i-1],s.values[i]
      local x1,y1=M.xy(a.fill,a.value,model.cap);local x2,y2=M.xy(c.fill,c.value,model.cap)
      local key=string.format("%.9f:%.9f:%.9f:%.9f",x1,y1,x2,y2)
      local seg=segments[key]
      if not seg then seg={x1,y1,x2,y2,indices={}};segments[key]=seg;order[#order+1]=seg end
      seg.indices[#seg.indices+1]=s.index
    end
  end
  for i,seg in ipairs(order) do seg.color=seg.indices[(i-1)%#seg.indices+1] end
  return order
end
local function native_plot(ctx,model,segments)
  local list=ctx.static;local b=M.bounds
  draw(ctx,list,"draw_rectangle",{left_top={0,0},right_bottom={32,32},color=bg,filled=true,draw_on_ground=true})
  for i=0,model.divisions do
    local _,y=M.xy(0,model.cap*i/model.divisions,model.cap)
    line(ctx,list,b.left,y,b.right,y,grid,1)
  end
  for i=0,4 do
    local x=M.xy(i/4,0,model.cap)
    line(ctx,list,x,b.top,x,b.bottom,grid,1)
  end
  line(ctx,list,b.left,b.bottom,b.right,b.bottom,axis,1)
  line(ctx,list,b.left,b.top,b.left,b.bottom,axis,1)
  -- Compatibility path: a low-alpha fringe behind a narrow opaque core.
  -- Draw every fringe first, so joins never cover the crisp centre strokes.
  for _,seg in ipairs(segments) do
    local c=M.colors[seg.color];local alpha=.18
    line(ctx,list,seg[1],seg[2],seg[3],seg[4],{c[1]*alpha,c[2]*alpha,c[3]*alpha,alpha},3.2)
  end
  for _,seg in ipairs(segments) do
    line(ctx,list,seg[1],seg[2],seg[3],seg[4],M.colors[seg.color],1.45)
  end
end
local function bitmap_plot(ctx,model,segments)
  -- Access to a missing LuaRendering member can itself throw on older builds.
  local ok,fn=pcall(function() return rendering.draw_bitmap end)
  if not ok or not fn then return false end
  local success,err=pcall(function()
    local pixels=bitmap.rasterize(M.width,M.height,M.bounds,model.divisions,segments,M.colors,bg,grid,axis)
    draw(ctx,ctx.static,"draw_bitmap",{bitmap_width=M.width,bitmap_height=M.height,bitmap_format="rgba8888",pixels=pixels,
      target=center,sprite_width=M.width/32,sprite_height=M.height/32,render_layer="object"})
  end)
  if not success then
    destroy(ctx.static);ctx.static={}
    log("[ETE] Bitmap graph unavailable, using native strokes: "..tostring(err))
  end
  return success
end
local function render_static(ctx,model)
  local b=M.bounds;local segments=segments_for(model)
  if bitmap_plot(ctx,model,segments) then ctx.backend="bitmap" else native_plot(ctx,model,segments);ctx.backend="native" end
  local list=ctx.static
  for i=0,model.divisions do
    local v=model.cap*i/model.divisions;local _,y=M.xy(0,v,model.cap)
    text(ctx,list,b.left-9,y,axis_number(v),"right")
  end
  for i=0,4 do
    local x=M.xy(i/4,0,model.cap)
    text(ctx,list,x,b.bottom+15,(i*25).."%","center")
  end
  -- At zero, thrust and consumption are zero; effectivity is undefined.
  local stopped={}
  for _,s in ipairs(model.series) do if s.off~=nil then stopped[#stopped+1]=s.index end end
  if #stopped>0 then
    local x,y=M.xy(0,0,model.cap)
    for i,index in ipairs(stopped) do circle(ctx,list,x,y,3-(i-1)*.65,M.colors[index]) end
  end
end
local function render_marker(ctx,entries,metric,level,fill)
  destroy(ctx.marker);ctx.marker={}
  local x=M.xy(fill/100,0,ctx.cap);local b=M.bounds
  line(ctx,ctx.marker,x,b.top,x,b.bottom,{.65,.71,.75,.9},1,true)
  local hits={}
  for _,entry in ipairs(entries) do
    local p=entry.curve and curve.evaluate(entry.curve,fill/100,level)
    local v=value(p,metric)
    if v~=nil then
      local _,y=M.xy(fill/100,v,ctx.cap);local n=0
      for _,previous in ipairs(hits) do if math.abs(previous-y)<.01 then n=n+1 end end
      hits[#hits+1]=y
      if n==0 then circle(ctx,ctx.marker,x,y,4.5,bg) end
      circle(ctx,ctx.marker,x,y,3.5-n*.75,M.colors[entry.index])
    end
  end
  ctx.fill=fill
end
local function refresh(chart,entries,metric,q,level,fill)
  local index=chart.player_index;local key=signature(entries,metric,q,level)
  local ctx=objects()[index];local camera=chart["ete-plot-camera"]
  if ctx and ctx.surface.valid and ctx.static[1] and ctx.static[1].valid and ctx.signature==key and camera and camera.valid and camera.surface_index==ctx.surface.index then
    if ctx.fill~=fill then render_marker(ctx,entries,metric,level,fill) end
    chart.tags={signature=key,fill=fill,cap=ctx.cap};return
  end
  M.release(index);chart.clear()
  local model=M.model(entries,metric,level)
  chart.tags={signature=key,fill=fill,cap=model.cap}
  if model.count==0 then
    if #entries>0 then chart.add{type="label",caption={"ete.analysis-graph-unavailable"}} end
    return
  end
  local heading=chart.add{type="label",caption={"ete.analysis-graph-axis-"..metric}};heading.style.font_color=M.colors[2]
  local legend=chart.add{type="table",name="ete-plot-legend",column_count=2};legend.style.horizontal_spacing=8;legend.style.vertical_spacing=0
  for _,entry in ipairs(entries) do
    if entry.curve then
      local row=legend.add{type="flow",direction="horizontal"};row.style.horizontal_spacing=5;row.style.vertical_align="center"
      local name=row.add{type="label",caption={"","━ ",entry.display_name or entry.name}};name.style.font_color=M.colors[entry.index]
    end
  end
  local s=surface();ctx={surface=s,index=index,signature=key,cap=model.cap,static={},marker={}};objects()[index]=ctx
  render_static(ctx,model);render_marker(ctx,entries,metric,level,fill)
  camera=chart.add{type="camera",name="ete-plot-camera",position=center,surface_index=s.index,zoom=zoom(index)}
  camera.style.width=M.width;camera.style.height=M.height;camera.style.margin=0;camera.style.padding=0
end
-- A graphics API/driver incompatibility must not make construction unusable.
function M.refresh(chart,entries,metric,q,level,fill)
  local ok,err=pcall(refresh,chart,entries,metric,q,level,fill)
  if not ok then
    M.release(chart.player_index);chart.clear();chart.tags={}
    chart.add{type="label",caption={"ete.analysis-render-error"}}
    log("[ETE] Propulsion Analysis rendering failed: "..tostring(err))
  end
end
return M
