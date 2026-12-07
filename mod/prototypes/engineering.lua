local prototypes = {}
local function copy(v) return table.deepcopy(v) end
local function add(p) if p then prototypes[#prototypes+1]=p end end
local base_thruster = data.raw.thruster and data.raw.thruster.thruster
local base_item = data.raw.item and data.raw.item.thruster
if not (base_thruster and base_item) then
  log("[ETE] Space Age thruster prototype not found; skipping ETE prototypes")
  return
end

-- GUI ghost sprite: dedicated asset shipped with the mod
-- (graphics/thruster-ghost.png, a clean RGBA crop of the thruster body).
-- Using our own file avoids depending on the thruster sprite atlas, whose
-- members (flame, background, pipes, tint masks) are unusable individually.
local ghost_size = 112
local ghost_w, ghost_h = 298, 553
add{
  type="sprite", name="ete-thruster-ghost",
  filename="__experimental-thruster-engine-ering__/graphics/thruster-ghost.png",
  size={ghost_w, ghost_h},
  scale=ghost_size / math.max(ghost_w, ghost_h)
}

local performance = require("shared.performance")
local loadout = require("shared.loadout")
local appearance = require("prototypes.thruster-appearance")
local components = performance.components
local available = {}
for _, c in ipairs(components) do
  if data.raw.item[c.item] and data.raw.recipe["ete-craft-" .. c.key] then
    available[#available + 1] = c
  else
    log("[ETE] Excluding " .. c.key .. " from thruster combinations; item or recipe prototype unavailable")
  end
end

local prom_available = data.raw.item["ete-promethium-resonance-core"] ~= nil
  and data.raw.recipe["ete-synthesize-promethium-core"] ~= nil

-- A variant is generated for every one- or two-component combination, with and without the late-game Promethean core.
local function scale(point, mods, prom, endpoint)
  local p=copy(point)
  local keys = {}
  for _, c in ipairs(mods) do keys[#keys+1] = c.key end
  local f = performance.multipliers(keys, prom, endpoint)
  p.fluid_volume=p.fluid_volume*f.volume; p.fluid_usage=p.fluid_usage*f.usage; p.effectivity=p.effectivity*f.efficiency
  return p
end
-- Display designations are deliberately independent of internal prototype IDs.
local function variant_localised_name(mods, prom)
  local keys = {}
  for _, component in ipairs(mods) do keys[#keys+1] = component.key end
  local synergy = performance.synergy(keys)
  local designation
  if synergy then
    designation = {"ete.thruster-design-" .. synergy.id}
  elseif #mods == 1 then
    designation = {"ete.thruster-design-" .. mods[1].key}
  else
    designation = {"ete.thruster-design-resonance"}
  end
  if prom then return {"ete.thruster-resonant-designation", designation} end
  return designation
end

-- Stable presentation order, independent of canonical prototype IDs.
-- Keep each standard design immediately before its resonant counterpart.
local variant_subgroup = "ete-engineered-thrusters"
local family_order = {
  ["afterburner"]=1, ["adaptive-combustion"]=2, ["thermal-overdrive"]=3,
  ["bioelectromagnetic-cruise"]=4, ["superconductive-acceleration"]=5,
  ["propellant-recovery"]=6,
  ["vulcanus-combustion-liner"]=7, ["fulgora-induction-coil"]=8,
  ["gleba-bioadaptive-lattice"]=9, ["aquilo-cryogenic-regulator"]=10,
  ["resonance"]=11
}
local function variant_order(keys, prom)
  local synergy = performance.synergy(keys)
  local family = synergy and synergy.id or keys[1] or "resonance"
  return string.format("%02d[%s]-%d", assert(family_order[family]), family, prom and 1 or 0)
end

-- Factoriopedia joins the item, entity and same-name primary recipe.
-- These recipes document the installed configuration only; the ETE bench
-- remains the sole normal means of installing components. No technology
-- unlocks these recipes, and they cannot generate inverse recycling recipes.
local function add_reference_recipe(name, mods, prom, display_name, order)
  local ingredients = {{type="item", name="thruster", amount=1}}
  for _, c in ipairs(mods) do
    ingredients[#ingredients+1] = {type="item", name=c.item, amount=1}
  end
  if prom then
    ingredients[#ingredients+1] = {type="item", name="ete-promethium-resonance-core", amount=1}
  end
  add{
    type="recipe", name=name, categories={"advanced-crafting"},
    subgroup=variant_subgroup, order=order,
    enabled=false, hidden=false, hidden_in_factoriopedia=false,
    hide_from_player_crafting=true, hide_from_stats=true,
    hide_from_signal_gui=true, allow_as_intermediate=false,
    allow_decomposition=false, allow_productivity=false, allow_quality=false,
    auto_recycle=false, energy_required=1,
    localised_name=display_name,
    localised_description={"ete.thruster-reference-recipe"},
    ingredients=ingredients, results={{type="item", name=name, amount=1}},
    main_product=name
  }
end
local function make_variant(mods,prom)
  -- Runtime loadouts are canonicalized alphabetically. Prototype names must use
  -- the exact same order, otherwise two-slot combinations have no matching entity.
  local sorted_mods = {}
  for _, component in ipairs(mods) do sorted_mods[#sorted_mods + 1] = component end
  table.sort(sorted_mods, function(a, b) return a.key < b.key end)
  local keys = {}
  for _, component in ipairs(sorted_mods) do keys[#keys + 1] = component.key end
  if #keys == 0 and not prom then return end
  local name = loadout.variant_name(keys, prom)
  local localised_name = variant_localised_name(sorted_mods, prom)
  local ent=copy(base_thruster); ent.name=name; ent.localised_name=localised_name; ent.minable={mining_time=0.1,result=name}
  ent.min_performance=scale(base_thruster.min_performance,mods,prom,"min"); ent.max_performance=scale(base_thruster.max_performance,mods,prom,"max")
  local order = variant_order(keys, prom)
  ent.subgroup=variant_subgroup; ent.order=order
  -- Keep the configured item as a placement option, but allow native ghost
  -- revival from a base thruster without destroying the ghost/history target.
  ent.placeable_by={{item=name,count=1},{item="thruster",count=1}}
  -- Base-item blueprints must not silently downgrade an installed ETE engine
  -- through the native upgrade/fast-replace path. Super-force may instead
  -- deconstruct/rebuild it with the original blueprint tags.
  ent.fast_replaceable_group="ete-engineered-"..name
  ent.next_upgrade=nil
  ent.hidden_in_factoriopedia=false
  local synergy = performance.synergy(keys)
  local family = synergy and synergy.id or keys[1] or "resonance"
  local flavor = {"ete.thruster-flavor-" .. family .. (prom and "-r3" or "")}
  ent.localised_description={"", flavor, "\n\n", {"ete.configured-thruster-description"}}

  -- Own native simulation for every variant; do not inherit a scene that
  -- instantiates the unmodified thruster. Factorio owns the native graph.
  ent.hidden=false
  ent.factoriopedia_alternative=nil
  ent.factoriopedia_simulation = {
    hide_factoriopedia_gradient = true,
    init = string.format([[
        game.simulation.camera_zoom = 1.1
        game.simulation.camera_position = {0, 2}
        for x = -12, 11, 1 do
          for y = -3, 6 do
            game.surfaces[1].set_tiles{{position = {x, y}, name = "empty-space"}}
          end
        end
        game.surfaces[1].create_entities_from_blueprint_string
        {
          string = "0eNql1bFuwyAQxvF3uRlLPiCOzatEHUhMGiQbLMBVK4t3j5NU6tIh0rdy/G/4LbfReVrdknwoZDbylxgymdNG2X8GOz3egp0dGSq3tObiElVBPozumwzXD0HFT+6VLDH74mN4RPu0YRb0Q6bdg98debEX1yyTLdeY5uYa1zDaZ1LFP32L9QOW91h+xPIOtHvZM2jPmD1j9ozZM2bPoL0E7SVmLzF7idlLzF6C9gq0V5i9wuwVZq8wewXaa9BeY/Yas9eYvcbs38v3q+uLm/dPf8db0JdL+bnw0MlBD8Oh161sdV/rHYnoqQA=",
          position = {0, 0}
        }
        game.surfaces[1].create_entity{
          name = %s,
          position = {0, 0},
          direction = defines.direction.north
        }
      ]], string.format("%q", name))
  }
  local item=copy(base_item); item.name=name; item.localised_name=localised_name; item.place_result=name; item.hidden_in_factoriopedia=false; item.subgroup=variant_subgroup; item.order=order
  item.localised_description=copy(ent.localised_description)
  item.hidden=false
  item.factoriopedia_alternative=nil
  appearance.apply(ent,item,keys,prom)
  add(ent)
  add(item)
  add_reference_recipe(name, sorted_mods, prom, localised_name, order)
end
local function combinations(start, chosen)
  for i=start,#available do
    chosen[#chosen+1]=available[i]
    make_variant(chosen,false); if prom_available then make_variant(chosen,true) end
    if #chosen<2 then combinations(i+1,chosen) end
    chosen[#chosen]=nil
  end
end
combinations(1,{})
if prom_available then make_variant({},true) end

add{type="custom-input",name="ete-open-interface",key_sequence="CONTROL + E",consuming="game-only"}
-- Follow the native Confirm binding (E by default), without blocking other GUIs.
add{type="custom-input",name="ete-confirm-gui",key_sequence="",linked_game_control="confirm-gui",consuming="none"}
add{type="custom-input",name="ete-open-catalog",key_sequence="CONTROL + SHIFT + E",consuming="game-only"}
-- Link to entity settings copy/paste (not the blueprint clipboard controls).
-- Empty key_sequence keeps Factorio's user binding; consuming="none" lets the
-- vanilla action and the ETE handler both run.
add{type="custom-input",name="ete-copy-config",linked_game_control="copy-entity-settings",key_sequence="",consuming="none"}
add{type="custom-input",name="ete-paste-config",linked_game_control="paste-entity-settings",key_sequence="",consuming="none"}
add{type="shortcut",name="ete-design-catalog",action="lua",order="z[ete]",style="blue",
  associated_control_input="ete-open-catalog",
  localised_name={"ete.catalog-title"},
  icon="__experimental-thruster-engine-ering__/graphics/icons/promethium-resonance-core.png",icon_size=64,
  small_icon="__experimental-thruster-engine-ering__/graphics/icons/promethium-resonance-core.png",small_icon_size=64}
data:extend(prototypes)
