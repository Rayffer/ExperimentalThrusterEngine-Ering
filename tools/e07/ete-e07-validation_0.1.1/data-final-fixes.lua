local expression=data.raw["utility-constants"].default.space_platform_acceleration_expression
assert(type(expression)=="string", "E07: missing acceleration expression")
data:extend{{type="mod-data",name="ete-e07-physics",data={expression=expression}}}
