local h = require("prototypes.items.helpers")
local asteroid_chunk = assert(h.find_item("promethium-asteroid-chunk"), "[ETE] Missing Promethium asteroid chunk")
if asteroid_chunk then
  local dust = h.make_component_item("ete-promethium-crystal-dust", asteroid_chunk, "a", true, 100, "ete-promethium-intermediates", "promethium-crystal-dust.png")
  if dust then data:extend({dust}) end
else
  log("[ETE] Promethium dust item unavailable; missing promethium-asteroid-chunk")
end

h.add_item("ete-promethium-thermal-null-containment-shell", "tungsten-carbide", "b", 100, true, "ete-promethium-intermediates", "promethium-thermal-matrix.png")
h.add_item("ete-promethium-resonance-confinement-coil", "holmium-plate", "c", 100, true, "ete-promethium-intermediates", "promethium-resonance-array.png")
h.add_item("ete-promethium-bio-damper", "bioflux", "d", 100, true, "ete-promethium-intermediates", "promethium-bio-damper.png")
h.add_item("ete-promethium-cryo-stabilizer", "lithium-plate", "e", 100, true, "ete-promethium-intermediates", "promethium-cryo-stabilizer.png")

if asteroid_chunk then
  local core = h.make_component_item("ete-promethium-resonance-core", asteroid_chunk, "e", true, 10, "ete-thruster-components", "promethium-resonance-core.png")
  if core then data:extend({core}) end
else
  log("[ETE] Promethium Resonance Core item unavailable; missing promethium-asteroid-chunk")
end
