local tips={}
local sample={name='ete-thruster-vulcanus-combustion-liner',localised_name={'ete.thruster-design-vulcanus-combustion-liner'}}
data={raw={thruster={thruster={name='thruster'},[sample.name]=sample}},extend=function(self,entries) for _,v in ipairs(entries) do tips[v.name]=v end end}
assert(loadfile('prototypes/tips-and-tricks.lua'))()
local tip=assert(tips['ete-engineering-guide-analysis-arrays'])
local root={children={}}
local function element(args,parent)
 local e={children={},style={},valid=true}
 for k,v in pairs(args or {}) do if k~='style' then e[k]=v end end
 e.add=function(a) local child=element(a,e);e.children[#e.children+1]=child;if a.name then assert(not e[a.name]);e[a.name]=child end;return child end
 return e
end
root=element({})
local demo_player={gui={screen=root}}
game={simulation={create_test_player=function()return demo_player end}}
assert(load(tip.simulation.init))()
local content=root.children[1].children[1]
local grid=content['ete-analysis-counts'];assert(grid.column_count==2)
for i,n in ipairs({'8','4'}) do
 local card=grid['ete-array-slot-'..i];local row=card['ete-array-controls']
 assert(row['ete-array-count-input-'..i].text==n and row['ete-array-count-input-'..i].style.font=='default-bold')
 assert(row['ete-analysis-count-plus-'..i].tooltip[1]=='ete.analysis-array-plus')
end
assert(content['ete-analysis-modes']['ete-analysis-mode-consumption'].toggled)
assert(content['ete-analysis-metrics']['ete-analysis-metric-thrust'].toggled)
assert(not tip.simulation.init:find('storage',1,true) and not tip.simulation.init:find('rendering',1,true))
print('PASS: localized native tip scene instantiates shared quantity, criterion, metric and slider controls without runtime state')
