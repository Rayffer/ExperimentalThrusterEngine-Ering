local sprites={}
data={extend=function(self,list) for _,s in ipairs(list) do assert(not sprites[s.name],s.name);sprites[s.name]=s end end}
assert(loadfile('prototypes/gui.lua'))()
local count=0
local planets={'empty','vulcanus','fulgora','gleba','aquilo'}
local function region(s,x,y,w,h)
  assert(s and s.x==x and s.y==y and s.width==w and s.height==h)
  assert(x>=0 and y>=0 and x+w<=1582 and y+h<=1776,s.name)
  assert(s.filename:match('/engineering%-schematic%.png$'))
end
for _,a in ipairs(planets) do for _,b in ipairs(planets) do
  if a=='empty' or a~=b then for _,r in ipairs({'off','on'}) do
    local suffix=a..'-'..b..'-'..r
    local x,y=(count%7)*226,math.floor(count/7)*296
    region(sprites['ete-schematic-'..suffix],x,y,226,296)
    assert(not sprites['ete-sim-preview-'..suffix])
    count=count+1
  end end
end end
assert(count==42)
local n=0;for _ in pairs(sprites) do n=n+1 end
assert(n==43 and sprites['ete-queue-waiting'])
print('PASS: all 42 original atlas regions, original cell mapping, queue sprite; retired simulator sprites removed')
