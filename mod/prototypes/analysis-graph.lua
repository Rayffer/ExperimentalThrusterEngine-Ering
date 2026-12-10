-- Use the native 10x10 white square as the palette source. No new PNGs,
-- changes to the engineering atlas, or assets-package version changes.
local palette={
  {"background",23,26,29},{"grid",52,59,64},{"cursor",92,96,98},
  {"series-1",199,209,219},{"series-2",102,191,250},
  {"series-3",242,161,71},{"series-4",219,120,184}
}
local sprites={}
for _,c in ipairs(palette) do
  sprites[#sprites+1]={type="sprite",name="ete-analysis-plot-"..c[1],
    filename="__core__/graphics/white-square.png",width=10,height=10,scale=1,
    flags={"gui-icon"},tint={r=c[2]/255,g=c[3]/255,b=c[4]/255,a=1}}
end
data:extend(sprites)
