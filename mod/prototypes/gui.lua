-- The atlas has seven columns, six rows, and 42 consecutive 226 x 296 cells.
-- Preserve the original ordering: first slot, second slot, core off/on.
local sprites={}
local planets={"empty","vulcanus","fulgora","gleba","aquilo"}
local root="__experimental-thruster-engine-ering-assets__/graphics/gui/"
local width,height,columns=226,296,7
-- One atlas cell per loadout, independent of how many sprite prototypes use it.
local cell_index=0
for _,first in ipairs(planets) do
  for _,second in ipairs(planets) do
    if first=="empty" or first~=second then
      for _,core in ipairs({"off","on"}) do
        local index=cell_index
        cell_index=cell_index+1
        sprites[#sprites+1]={type="sprite",name="ete-schematic-"..first.."-"..second.."-"..core,
          filename=root.."engineering-schematic.png",x=(index%columns)*width,
          y=math.floor(index/columns)*height,width=width,height=height,scale=1}

        sprites[#sprites+1]={type="sprite",name="ete-sim-preview-"..first.."-"..second.."-"..core,
          filename=root.."engineering-schematic.png",x=(index%columns)*width+42,
          y=math.floor(index/columns)*height,width=142,height=height,scale=1}
      end
    end
  end
end
assert(cell_index==42,"ETE engineering atlas cell count mismatch")
sprites[#sprites+1]={type="sprite",name="ete-queue-waiting",filename=root.."queue-waiting.png",width=64,height=64,scale=1}
data:extend(sprites)
