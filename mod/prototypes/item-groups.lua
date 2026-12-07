local groups = data.raw["item-subgroup"]
local function after(name, anchor)
  local base = assert(groups[anchor], "[ETE] Missing vanilla item subgroup: " .. anchor)
  return {type="item-subgroup", name=name, group=base.group, order=(base.order or "") .. "-ete"}
end
local thruster = assert(data.raw.item.thruster, "[ETE] Space Age thruster not found")
data:extend({
  after("ete-vulcanus-intermediates", "vulcanus-processes"),
  after("ete-fulgora-intermediates", "fulgora-processes"),
  after("ete-gleba-intermediates", "agriculture-products"),
  after("ete-aquilo-intermediates", "aquilo-processes"),
  -- Own contiguous row/block after native thrusters, before the ETE components.
  {type="item-subgroup", name="ete-engineered-thrusters", group=groups[thruster.subgroup].group,
    order=(groups[thruster.subgroup].order or "") .. "-a[ete-thrusters]"},
  after("ete-thruster-components", thruster.subgroup),
  {type="item-subgroup", name="ete-promethium-intermediates", group="intermediate-products", order="x"}
})
