-- One source of truth for data-stage prototypes and runtime diagnostics.
local components = {
  {key="vulcanus-combustion-liner", item="ete-vulcanus-combustion-liner", volume=0.90, usage=1.40, efficiency=0.95},
  {key="fulgora-induction-coil", item="ete-fulgora-induction-coil", volume=1.02, usage=1.05, efficiency=1.25},
  {key="gleba-bioadaptive-lattice", item="ete-gleba-symbiotic-combustion-chamber", volume=1.12, usage=0.75, efficiency=1.40},
  {key="aquilo-cryogenic-regulator", item="ete-aquilo-cryogenic-regulator", volume=0.85, usage=0.90, efficiency=1.40}
}
local by_key = {}
for _, c in ipairs(components) do by_key[c.key] = c end
local core = {volume=0.96, usage=0.95, efficiency=1.10}
local function pair_key(a,b)
  if a>b then a,b=b,a end
  return a.."|"..b
end
-- Entries are signed fractional bonuses, not complete multipliers.
-- "both" applies to both endpoints; min/max only to that endpoint.
local synergies = {}
local function add(a,b,id,effects)
  synergies[pair_key(components[a].key,components[b].key)] = {id=id,effects=effects}
end
add(1,2,"afterburner",{{endpoint="max",stat="usage",bonus=0.25}})
-- Chimera: higher low-fill thrust in exchange for more propellant per second.
add(1,3,"adaptive-combustion",{{endpoint="min",stat="usage",bonus=0.50}})
add(1,4,"thermal-overdrive",{{endpoint="max",stat="efficiency",bonus=0.18}})
add(2,3,"bioelectromagnetic-cruise",{{endpoint="min",stat="efficiency",bonus=0.35}})
-- Aurora: earlier full-flow response, with a modest increase in rated flow.
add(2,4,"superconductive-acceleration",{{endpoint="both",stat="volume",bonus=-0.22},{endpoint="max",stat="usage",bonus=0.08}})
add(3,4,"propellant-recovery",{{endpoint="max",stat="usage",bonus=-0.10},{endpoint="max",stat="efficiency",bonus=0.15}})
local function synergy(modules)
  if #modules ~= 2 or modules[1]==modules[2] then return nil end
  return synergies[pair_key(modules[1],modules[2])]
end
local function multipliers(modules, prom, endpoint)
  local f={volume=1,usage=1,efficiency=1}
  for _, key in ipairs(modules) do
    local c=by_key[key]
    if c then for stat in pairs(f) do f[stat]=f[stat]*c[stat] end end
  end
  if prom then for stat in pairs(f) do f[stat]=f[stat]*core[stat] end end
  local s=synergy(modules)
  if s then
    local amplification=prom and 3 or 1
    for _,effect in ipairs(s.effects) do
      if effect.endpoint=="both" or effect.endpoint==(endpoint or "max") then
        f[effect.stat]=f[effect.stat]*(1+effect.bonus*amplification)
      end
    end
  end
  return f
end
-- Copy the final vanilla curve before applying ETE's relative multipliers.
local function scaled_point(point,modules,prom,endpoint)
  local p=table.deepcopy(point)
  local f=multipliers(modules,prom,endpoint)
  p.fluid_volume=p.fluid_volume*f.volume
  p.fluid_usage=p.fluid_usage*f.usage
  p.effectivity=p.effectivity*f.efficiency
  return p
end
return {scaled_point=scaled_point,components=components,by_key=by_key,core=core,synergy=synergy,multipliers=multipliers}
