-- E04c: deterministic software antialiasing. A 4x4 subpixel coverage mask
-- per output pixel is unioned across adjacent segments before compositing.
-- No engine objects or persistent storage here. Only called for static plots.
local M={samples=4}
local floor,ceil,min,max=math.floor,math.ceil,math.min,math.max
local function byte(v) return max(0,min(255,floor(v*255+.5))) end
local function rgb(c) return string.char(byte(c[1]),byte(c[2]),byte(c[3]),255) end
local bits={};for i=0,15 do bits[i+1]=2^i end
local function add_segment(mask,w,h,seg,r)
  local x1,y1,x2,y2=seg[1],seg[2],seg[3],seg[4]
  local dx,dy=x2-x1,y2-y1;local len=dx*dx+dy*dy
  if len==0 then return end
  local radius2=r*r
  for y=max(0,floor(min(y1,y2)-r)),min(h-1,ceil(max(y1,y2)+r)-1) do
    for x=max(0,floor(min(x1,x2)-r)),min(w-1,ceil(max(x1,x2)+r)-1) do
      local k=y*w+x+1;local old=mask[k] or 0
      if old~=65535 then
        local n=old
        for sy=0,3 do for sx=0,3 do
          local bit=bits[sy*4+sx+1]
          if floor(n/bit)%2==0 then
            local px,py=x+(sx+.5)/4-x1,y+(sy+.5)/4-y1
            local t=max(0,min(1,(px*dx+py*dy)/len))
            local ex,ey=px-t*dx,py-t*dy
            if ex*ex+ey*ey<=radius2 then n=n+bit end
          end
        end end
        if n>0 then mask[k]=n end
      end
    end
  end
end
local function blend(base,c,alpha)
  local r,g,b=base:byte(1,3)
  return string.char(floor(r*(1-alpha)+byte(c[1])*alpha+.5),floor(g*(1-alpha)+byte(c[2])*alpha+.5),floor(b*(1-alpha)+byte(c[3])*alpha+.5),255)
end
-- All pixels are opaque: pre-composite onto the dark graph background to
-- avoid driver-dependent transparent bitmap blending. Native text/marker
-- objects stay above this bitmap. Coordinates match the old graph exactly.
function M.rasterize(w,h,b,divisions,segments,colors,bg,grid,axis)
  local base,gridpx,axispx=rgb(bg),rgb(grid),rgb(axis)
  local pixels={}
  local function put(x,y,c) if x>=0 and x<w and y>=0 and y<h then pixels[y*w+x+1]=c end end
  for i=0,divisions do
    local y=floor(b.bottom-i/divisions*(b.bottom-b.top)+.5)
    for x=b.left,b.right do put(x,y,gridpx) end
  end
  for i=0,4 do
    local x=floor(b.left+i/4*(b.right-b.left)+.5)
    for y=b.top,b.bottom do put(x,y,gridpx) end
  end
  for x=b.left,b.right do put(x,b.bottom,axispx) end
  for y=b.top,b.bottom do put(b.left,y,axispx) end
  local masks={}
  for i=1,#colors do masks[i]={} end
  for _,s in ipairs(segments) do add_segment(masks[s.color],w,h,s,0.95) end
  for i,c in ipairs(colors) do
    for k,n in pairs(masks[i]) do
      local count=0
      for _=1,16 do count=count+n%2;n=floor(n/2) end
      pixels[k]=blend(pixels[k] or base,c,count/16)
    end
  end
  local rows={};local row={}
  for y=0,h-1 do
    for x=1,w do row[x]=pixels[y*w+x] or base end
    rows[y+1]=table.concat(row)
  end
  return table.concat(rows)
end
return M
