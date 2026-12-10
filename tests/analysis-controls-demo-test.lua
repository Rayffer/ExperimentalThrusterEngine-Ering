local tips={}
data={raw={thruster={thruster={name='thruster'}}},extend=function(self,entries) for _,v in ipairs(entries) do tips[v.name]=v end end}
assert(loadfile('prototypes/tips-and-tricks.lua'))()
local root=assert(tips['ete-engineering-guide-analysis'])
assert(root.indent==1 and root.image and not root.simulation)
assert(io.open('graphics/tips/analysis-overview.png','rb')):close()
local prev=root.order
for _,suffix in ipairs({'graphs','constraints','arrays'}) do
 local tip=assert(tips['ete-engineering-guide-analysis-'..suffix])
 assert(tip.indent==2 and tip.order>prev and tip.category==root.category)
 prev=tip.order
end
print('PASS: overview image exists; nested tips ordered after parent')
