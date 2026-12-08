-- Frozen 0.7.0 atlas order and coordinates. Any changes require explicit review.
local expected={
  {"ete-schematic-empty-empty-off",0,0},
  {"ete-schematic-empty-empty-on",226,0},
  {"ete-schematic-empty-vulcanus-off",452,0},
  {"ete-schematic-empty-vulcanus-on",678,0},
  {"ete-schematic-empty-fulgora-off",904,0},
  {"ete-schematic-empty-fulgora-on",1130,0},
  {"ete-schematic-empty-gleba-off",1356,0},
  {"ete-schematic-empty-gleba-on",0,296},
  {"ete-schematic-empty-aquilo-off",226,296},
  {"ete-schematic-empty-aquilo-on",452,296},
  {"ete-schematic-vulcanus-empty-off",678,296},
  {"ete-schematic-vulcanus-empty-on",904,296},
  {"ete-schematic-vulcanus-fulgora-off",1130,296},
  {"ete-schematic-vulcanus-fulgora-on",1356,296},
  {"ete-schematic-vulcanus-gleba-off",0,592},
  {"ete-schematic-vulcanus-gleba-on",226,592},
  {"ete-schematic-vulcanus-aquilo-off",452,592},
  {"ete-schematic-vulcanus-aquilo-on",678,592},
  {"ete-schematic-fulgora-empty-off",904,592},
  {"ete-schematic-fulgora-empty-on",1130,592},
  {"ete-schematic-fulgora-vulcanus-off",1356,592},
  {"ete-schematic-fulgora-vulcanus-on",0,888},
  {"ete-schematic-fulgora-gleba-off",226,888},
  {"ete-schematic-fulgora-gleba-on",452,888},
  {"ete-schematic-fulgora-aquilo-off",678,888},
  {"ete-schematic-fulgora-aquilo-on",904,888},
  {"ete-schematic-gleba-empty-off",1130,888},
  {"ete-schematic-gleba-empty-on",1356,888},
  {"ete-schematic-gleba-vulcanus-off",0,1184},
  {"ete-schematic-gleba-vulcanus-on",226,1184},
  {"ete-schematic-gleba-fulgora-off",452,1184},
  {"ete-schematic-gleba-fulgora-on",678,1184},
  {"ete-schematic-gleba-aquilo-off",904,1184},
  {"ete-schematic-gleba-aquilo-on",1130,1184},
  {"ete-schematic-aquilo-empty-off",1356,1184},
  {"ete-schematic-aquilo-empty-on",0,1480},
  {"ete-schematic-aquilo-vulcanus-off",226,1480},
  {"ete-schematic-aquilo-vulcanus-on",452,1480},
  {"ete-schematic-aquilo-fulgora-off",678,1480},
  {"ete-schematic-aquilo-fulgora-on",904,1480},
  {"ete-schematic-aquilo-gleba-off",1130,1480},
  {"ete-schematic-aquilo-gleba-on",1356,1480},
}
local actual
data={extend=function(_,sprites) actual=sprites end}
require("prototypes.gui")
assert(#actual==#expected+1)
for i,row in ipairs(expected) do
  local s=actual[i]
  assert(s.name==row[1] and s.x==row[2] and s.y==row[3],row[1])
  assert(s.type=="sprite" and s.width==226 and s.height==296 and s.scale==1,row[1])
  assert(s.filename=="__experimental-thruster-engine-ering-assets__/graphics/gui/engineering-schematic.png",row[1])
end
local s=actual[#actual]
assert(s.name=="ete-queue-waiting" and s.type=="sprite" and s.width==64 and s.height==64 and s.scale==1)
assert(s.filename=="__experimental-thruster-engine-ering-assets__/graphics/gui/queue-waiting.png")
print("PASS: all 42 atlas cells and waiting marker match the 0.7.0 definitions")
