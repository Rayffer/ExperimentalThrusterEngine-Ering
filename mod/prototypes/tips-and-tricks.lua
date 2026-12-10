-- Documentation is visible independently of technology unlocks. New IDs
-- avoid inheriting locked per-player tip states from versions 0.6.0/0.6.1.
local category="ete-engineering"
local assets="__experimental-thruster-engine-ering-assets__/graphics/tips/"
data:extend{{type="tips-and-tricks-item-category",name=category,order="z[ete]"}}
local function tip(suffix,order,tag,options)
  local t={type="tips-and-tricks-item",name="ete-engineering-guide-"..suffix,
    category=category,order=order,indent=suffix=="bench" and 0 or 1,
    tag=tag,starting_status="unlocked"}
  for k,v in pairs(options or {}) do t[k]=v end
  data:extend{t}
end
local base=data.raw.thruster and data.raw.thruster["thruster"]
local sim=base and base.factoriopedia_simulation
if sim then sim=table.deepcopy(sim); sim.length=480 end
local sample=data.raw.thruster and data.raw.thruster["ete-thruster-vulcanus-combustion-liner"]
local sample_sim=sample and sample.factoriopedia_simulation
if sample_sim then sample_sim=table.deepcopy(sample_sim); sample_sim.length=480 end
-- These run only in Factorio's isolated tip simulation, not on a live ship.
-- Reuse the existing ETE Factoriopedia scene rather than importing a save.
local flow_scene, blueprint_scene
if sample_sim and sample_sim.init then
  flow_scene=table.deepcopy(sample_sim)
  flow_scene.update=[[
    if game.tick % 6 == 0 then
      for _,engine in pairs(game.surfaces[1].find_entities_filtered{type="thruster"}) do
        if game.tick % 480 < 240 then
          engine.insert_fluid{name="thruster-fuel",amount=25}
          engine.insert_fluid{name="thruster-oxidizer",amount=25}
        else
          engine.insert_fluid{name="thruster-fuel",amount=200}
          engine.insert_fluid{name="thruster-oxidizer",amount=200}
        end
        if game.tick % 480 == 0 then engine.clear_fluid_inside() end
      end
    end
  ]]
  blueprint_scene=table.deepcopy(sample_sim)
  blueprint_scene.update=[[
    local phase=game.tick % 480
    if phase==1 or phase==241 then
      local surface=game.surfaces[1]
      for _,e in pairs(surface.find_entities_filtered{position={0,0},type={"thruster","entity-ghost"}}) do e.destroy() end
      local args={position={0,0},direction=defines.direction.north,force="player"}
      if phase==1 then
        args.name="entity-ghost"; args.inner_name="ete-thruster-vulcanus-combustion-liner"
      else args.name="ete-thruster-vulcanus-combustion-liner" end
      surface.create_entity(args)
    end
  ]]
end
tip("bench","a[bench]","[item=thruster]",{image=assets.."bench.png"})
tip("components","b[components]","[item=ete-vulcanus-combustion-liner]",{image=assets.."components.png"})
tip("performance","c[performance]","[item=thruster]",{simulation=flow_scene or sim or sample_sim})
tip("synergies","d[synergies]","[item=ete-fulgora-induction-coil]",{image=assets.."synergies.png"})
tip("resonance","e[resonance]","[item=ete-promethium-resonance-core]",{image=assets.."resonance.png"})
tip("blueprints","f[blueprints]","[item=blueprint]",{simulation=blueprint_scene or sample_sim or sim})
-- Generate a native, localized demonstration using the same view as control.lua.
-- The demo never loads ETE runtime scripts and never reads actual discoveries.
local catalog_gui=require("shared.catalog-gui")
tip("catalog","g[catalog]","[item=ete-aquilo-cryogenic-regulator]",{
  simulation={
    init=catalog_gui.simulation_init(function(name) return data.raw.thruster[name]~=nil end),
    init_update_count=1, volume_modifier=0,
    game_view_settings={show_quickbar=false,show_shortcut_bar=false,show_minimap=false,
      show_research_info=false,show_side_menu=false,show_alert_gui=false,show_tool_bar=false,
      show_surface_list=false,show_hotkey_suggestions=false}
  }
})

-- Propulsion Analysis now has its own overview entry with a full UI image,
-- followed by nested explanatory entries.
local analysis_assets="__experimental-thruster-engine-ering__/graphics/tips/"
tip("analysis","h[analysis]-a","[item=thruster]",{image=analysis_assets.."analysis-overview.png"})
tip("analysis-graphs","h[analysis]-b","[item=thruster]",{indent=2})
tip("analysis-constraints","h[analysis]-c","[item=thruster]",{indent=2})
tip("analysis-arrays","h[analysis]-d","[item=thruster]",{indent=2})

