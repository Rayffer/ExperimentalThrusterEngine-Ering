-- Selective rendering: native Space Age body with synchronized component overlays.
-- Exhaust lookup textures and existing propulsion illumination are unchanged.
local appearance={}
local performance=require("shared.performance")
local path="__experimental-thruster-engine-ering__/graphics/thruster-appearance/"
local palette={
  ["vulcanus"]={body={1.0000,0.7500,0.5900}, exhaust={1.0000,0.3882,0.2118}},
  ["fulgora"]={body={0.8800,0.7000,1.0000}, exhaust={0.9059,0.3490,0.7882}},
  ["gleba"]={body={0.7800,0.9300,0.5800}, exhaust={0.6471,0.8667,0.2078}},
  ["aquilo"]={body={0.6800,0.8700,1.0000}, exhaust={0.7569,0.9098,1.0000}},
  ["afterburner"]={body={1.0000,0.8400,0.5900}, exhaust={1.0000,0.6667,0.2196}},
  ["adaptive-combustion"]={body={0.9100,0.9100,0.6500}, exhaust={0.7804,0.7882,0.3020}},
  ["thermal-overdrive"]={body={0.6800,0.8000,1.0000}, exhaust={0.3216,0.6157,1.0000}},
  ["bioelectromagnetic-cruise"]={body={0.6600,1.0000,0.7000}, exhaust={0.2784,0.8392,0.4157}},
  ["superconductive-acceleration"]={body={0.8200,0.7200,1.0000}, exhaust={0.6588,0.4745,1.0000}},
  ["propellant-recovery"]={body={0.6500,1.0000,0.9400}, exhaust={0.2157,0.8863,0.8392}},
  ["resonance"]={body={1.0000,0.4800,0.5600}, exhaust={0.9412,0.2667,0.3922}},
}
local function family(keys)
  local synergy=performance.synergy(keys)
  if synergy then return synergy.id end
  if #keys==1 then return string.match(keys[1],"^[^-]+") end
  return "resonance"
end
local function tint_sprite(s,t)
  if type(s)~="table" then return end
  if s.layers then
    for _,layer in pairs(s.layers) do tint_sprite(layer,t) end
  elseif not s.draw_as_shadow then
    local old=s.tint
    -- Preserve existing alpha, especially additive visualisations.
    s.tint={r=t[1],g=t[2],b=t[3],a=old and (old.a or old[4] or 1) or 1}
  end
end
-- Only attach the overlays to the exact native sheet layout they were built for.
-- A changed body atlas from another mod must not cause invalid frame coordinates.
local function native_body_layer(animation)
  if type(animation)~="table" then return nil end
  if animation.layers then
    for _,layer in ipairs(animation.layers) do
      local native=native_body_layer(layer)
      if native then return native end
    end
    return nil
  end
  local f=animation.filenames
  if animation.width==264 and animation.height==542 and animation.frame_count==64
    and animation.line_length==8 and animation.lines_per_file==4
    and f and #f==2
    and f[1]=="__space-age__/graphics/entity/thruster/thruster-1.png"
    and f[2]=="__space-age__/graphics/entity/thruster/thruster-2.png" then
    return animation
  end
end
local warned=false
local function add_details(g,keys,prom)
  local base=native_body_layer(g.animation)
  if not base then
    if not warned then
      log("[ETE] Thruster atlas differs from expected native layout; localized body overlays skipped.")
      warned=true
    end
    return
  end
  local layers=g.animation.layers or {g.animation}
  local function overlay(name,glow)
    local layer=table.deepcopy(base)
    layer.filenames={path..name.."-detail-1.png",path..name.."-detail-2.png"}
    layer.tint=nil
    layer.apply_runtime_tint=false
    layer.draw_as_shadow=false
    layer.draw_as_light=false
    layer.draw_as_glow=glow or false
    layer.blend_mode=glow and "additive" or "normal"
    -- Standard straight-alpha PNG; let the engine premultiply on loading.
    layer.premul_alpha=true
    layers[#layers+1]=layer
  end
  for _,key in ipairs(keys) do overlay(string.match(key,"^[^-]+"),false) end
  if prom then
    overlay("resonance",false)
    overlay("resonance-glow",true)
  end
  g.animation={layers=layers}
end
local function icon_for(proto,model,prom)
  local icons=proto.icons and table.deepcopy(proto.icons) or {{icon=proto.icon,icon_size=proto.icon_size or 64}}
  if not icons[1] or not icons[1].icon then return end
  -- Untinted native icon with family marker and optional resonant badge.
  icons[#icons+1]={icon=path..model.."-marker.png",icon_size=64}
  if prom then icons[#icons+1]={icon=path.."resonant-marker.png",icon_size=64} end
  proto.icon=nil; proto.icons=icons
end
function appearance.apply(ent,item,keys,prom)
  local model=family(keys)
  local p=palette[model]
  local body=prom and palette.resonance.body or p.body
  local g=ent.graphics_set
  if g then
    add_details(g,keys,prom)
    -- Leave ordinary connection metal untouched. Preserve the exact 0.5.1
    -- treatment of propulsion lighting, flame sprites and plume visualizations.
    for _,visual in pairs(g.working_visualisations or {}) do
      if not (visual.name and string.match(visual.name,"^pipe%-")) then
        tint_sprite(visual.animation,visual.fadeout and p.exhaust or body)
      end
    end
    if g.flame_effect then
      g.flame_effect.filename=path..model.."-flame.png"
    end
    if g.flame then tint_sprite(g.flame,p.exhaust) end
  end
  for _,visual in pairs(ent.plumes and ent.plumes.stateless_visualisations or {}) do
    if visual.animation and visual.animation.draw_as_glow then
      tint_sprite(visual.animation,p.exhaust)
    end
  end
  icon_for(ent,model,prom)
  icon_for(item,model,prom)
end
return appearance
