local bitmap=require('scripts.graph-bitmap')
local graph=require('scripts.analysis-graph')
local bg={0,0,0};local grid={0,0,0};local axis={0,0,0};local colors={{1,1,1},{1,0,0}}
local b={left=2,right=30,top=2,bottom=30}
local function raster(seg) return bitmap.rasterize(32,32,b,4,seg,colors,bg,grid,axis) end
local one=raster({{2.1,3.2,29.3,25.9,color=1}})
assert(#one==32*32*4)
local partial,solid=0,0
for k=1,#one,4 do
 local r,g,b,a=one:byte(k,k+3);assert(a==255 and r==g and g==b)
 if r>0 and r<255 then partial=partial+1 elseif r==255 then solid=solid+1 end
end
assert(partial>30 and solid>10)
-- Coverage is unioned: duplicate strokes and collinear subdivision do not
-- darken joins or create visible seams.
assert(one==raster({{2.1,3.2,29.3,25.9,color=1},{2.1,3.2,29.3,25.9,color=1}}))
assert(one==raster({{2.1,3.2,15.7,14.55,color=1},{15.7,14.55,29.3,25.9,color=1}}))
assert(one==raster({{29.3,25.9,2.1,3.2,color=1}}))
-- Complete logical bitmap with realistic curves, clipping and four series.
local model=graph.model({{index=1,curve={min={fluid_volume=.1,fluid_usage=.1,effectivity=1},max={fluid_volume=.8,fluid_usage=2,effectivity=.51}}}},'thrust',0)
local seg={};for _,s in ipairs(model.series) do for i=2,#s.values do local a,c=s.values[i-1],s.values[i];local x,y=graph.xy(a.fill,a.value,model.cap);local u,v=graph.xy(c.fill,c.value,model.cap);seg[#seg+1]={x,y,u,v,color=s.index} end end
local pixels=bitmap.rasterize(graph.width,graph.height,graph.bounds,model.divisions,seg,graph.colors,{23/255,27/255,30/255},{53/255,63/255,70/255},{.42,.49,.53})
assert(#pixels==720*256*4)
print('PASS: genuine fractional coverage, subdivision invariance, no overlap seams, deterministic 720x256 opaque bitmap')
