-- Shared body overlays and paired masked light atlases; preserve vanilla icon markers.
-- Native rendering pipeline; R3 uses a dedicated crimson flame lookup and plume accents.
local appearance={}
local performance=require("shared.performance")
local path="__experimental-thruster-engine-ering-assets__/graphics/thruster-appearance/"
local resonance_path="__experimental-thruster-engine-ering-assets-r3__/graphics/thruster-appearance/"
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
-- Mix towards crimson at the existing peak channel, preserving the family colour.
local function crimson_mix(t,amount)
  local peak=math.max(t[1],t[2],t[3])
  return {t[1]*(1-amount)+peak*amount,t[2]*(1-amount)+peak*0.12*amount,t[3]*(1-amount)+peak*0.34*amount}
end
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
-- Multiply only the hull tint; leave family hardware, arrows and shadows intact.
local function tint_resonant_hull(s)
  if type(s)~="table" then return end
  if s.layers then
    for _,layer in pairs(s.layers) do tint_resonant_hull(layer) end
  elseif not (s.draw_as_shadow or s.draw_as_light or s.draw_as_glow) then
    local c=s.tint or {}
    s.tint={r=(c.r or c[1] or 1),g=(c.g or c[2] or 1)*0.82,b=(c.b or c[3] or 1)*0.86,a=c.a or c[4] or 1}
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
local native_path="__space-age__/graphics/entity/thruster/"
local function replace_atlases(g,model,prom)
  local body=g.animation
  if not body or body.layers or not native_body_layer(body) then return false end
  local light
  for _,v in pairs(g.working_visualisations or {}) do
    local a=v.animation
    if v.fadeout and a and not a.layers and a.width==384 and a.height==832
      and a.frame_count==64 and a.line_length==8 and a.lines_per_file==4
      and a.filenames and #a.filenames==2
      and a.filenames[1]==native_path.."thruster-light-1.png"
      and a.filenames[2]==native_path.."thruster-light-2.png" then
      light=a; break
    end
  end
  if not light then return false end
  local prefix=(prom and resonance_path or path).."complete/"..model..(prom and "-r3" or "")
  local layers={body}
  local function overlay(stem,root,blend)
    local a=table.deepcopy(body)
    a.filenames={root.."complete/"..stem.."-1.png",root.."complete/"..stem.."-2.png"}
    a.tint=nil
    a.apply_runtime_tint=false
    a.draw_as_shadow=false
    a.draw_as_light=false
    a.draw_as_glow=false
    a.blend_mode=blend or "normal"
    a.premul_alpha=true
    layers[#layers+1]=a
  end
  -- G01: native hull colour is unchanged. The shared additive reflection sits below
  -- the opaque family hardware and core, so those layers retain their occlusion.
  if prom then overlay("resonance-r3-hull-reflection",resonance_path,"additive") end
  if model~="resonance" then
    if prom then overlay(model.."-r3-overlay",resonance_path)
    else overlay(model.."-overlay",path) end
  end
  if prom then overlay("resonance-r3-overlay",path) end
  g.animation={layers=layers}
  light.filenames={prefix.."-light-1.png",prefix.."-light-2.png"}
  return light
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
  local body=prom and {p.body[1],p.body[2]*0.88,p.body[3]*0.91} or p.body
  local strength=(model=="aquilo" or model=="adaptive-combustion" or model=="thermal-overdrive") and 0.65 or 1
  local exhaust=prom and crimson_mix(p.exhaust,(model=="resonance" and 0.55 or 0.42)*strength) or p.exhaust
  local plume=prom and crimson_mix(p.exhaust,(model=="resonance" and 0.45 or 0.34)*strength) or p.exhaust
  local g=ent.graphics_set
  local paired_light=false
  if g then
    paired_light=replace_atlases(g,model,prom)
    -- Keep the previous safe fallback for non-native graphics; do not attach unaligned reflections.
    if prom and not paired_light then tint_resonant_hull(g.animation) end
    if not paired_light and not warned then
      log("[ETE] Thruster atlas differs from expected native layout; using tint-only fallback to avoid unpaired light and old mount artifacts.")
      warned=true
    end
    -- Leave connections and paired emissive hardware untouched. Tint only unpaired exhaust light.
    for _,visual in pairs(g.working_visualisations or {}) do
      if visual.animation~=paired_light and not (visual.name and string.match(visual.name,"^pipe%-")) then
        tint_sprite(visual.animation,visual.fadeout and exhaust or body)
      end
    end
    if g.flame_effect then
      g.flame_effect.filename=path..model..(prom and "-r3" or "").."-flame.png"
    end
    if g.flame then tint_sprite(g.flame,exhaust) end
  end
  for _,visual in pairs(ent.plumes and ent.plumes.stateless_visualisations or {}) do
    if visual.animation and visual.animation.draw_as_glow then
      tint_sprite(visual.animation,plume)
    end
  end
  icon_for(ent,model,prom)
  icon_for(item,model,prom)
end
return appearance
