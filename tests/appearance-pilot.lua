local function copy(t) if type(t)~='table' then return t end local r={} for k,v in pairs(t) do r[k]=copy(v) end return r end
table.deepcopy=copy;log=function()end
local a=require('prototypes.thruster-appearance')
local p=require('shared.performance')
local prefix='__space-age__/graphics/entity/thruster/'
local root='__experimental-thruster-engine-ering-assets__/graphics/thruster-appearance/'
local function native(light)
 local stem=light and 'thruster-light' or 'thruster'
 return {width=light and 384 or 264,height=light and 832 or 542,frame_count=64,line_length=8,lines_per_file=4,animation_speed=.5,scale=.5,shift={0,3},filenames={prefix..stem..'-1.png',prefix..stem..'-2.png'},blend_mode=light and 'additive' or nil,draw_as_glow=light or nil}
end
local function exists(name) local f=assert(io.open(name:gsub('^__experimental%-thruster%-engine%-ering%-assets__/','../assets/'),'rb'),name);f:close() end
local count=0
local palette={vulcanus={1,.3882,.2118},fulgora={.9059,.349,.7882},gleba={.6471,.8667,.2078},aquilo={.7569,.9098,1},afterburner={1,.6667,.2196},['adaptive-combustion']={.7804,.7882,.3020},['thermal-overdrive']={.3216,.6157,1},['bioelectromagnetic-cruise']={.2784,.8392,.4157},['superconductive-acceleration']={.6588,.4745,1},['propellant-recovery']={.2157,.8863,.8392},resonance={.9412,.2667,.3922}}
local function check_tint(t,c,a,alpha)
 local peak=math.max(c[1],c[2],c[3]);local red={1,.12,.34}
 for i,k in ipairs({'r','g','b'}) do assert(math.abs(t[k]-(c[i]*(1-a)+peak*red[i]*a))<1e-8,k) end
 assert(t.a==alpha)
end
local function check(keys,prom,broken)
 local body,light=native(false),native(true);if broken then light.width=1 end
 local ent={icon='native.png',icon_size=64,graphics_set={animation=body,working_visualisations={{name='pipe-1',animation={filename='pipe.png'}},{fadeout=true,animation=light}}}}
 ent.graphics_set.flame_effect={filename='native-effect.png',width=384,height=832}
 ent.graphics_set.flame={filename='native-flame.png',tint={r=1,g=1,b=1,a=.7}}
 ent.plumes={stateless_visualisations={{animation={draw_as_glow=true,tint={r=1,g=1,b=1,a=.6}},period=12},{animation={filename='smoke.png',tint={r=.4,g=.5,b=.6,a=.5}},period=20}}}
 local item={icon='native.png',icon_size=64};a.apply(ent,item,keys,prom)
 local sy=p.synergy(keys); local model=sy and sy.id or (#keys==1 and keys[1]:match('^[^-]+') or 'resonance')
 local c=palette[model]
 local strength=(model=="aquilo" or model=="adaptive-combustion" or model=="thermal-overdrive") and .65 or 1
 assert(ent.graphics_set.flame_effect.filename==root..model..(prom and '-r3' or '')..'-flame.png');exists(ent.graphics_set.flame_effect.filename)
 assert(ent.graphics_set.flame_effect.width==384 and ent.graphics_set.flame_effect.height==832)
 check_tint(ent.graphics_set.flame.tint,c,prom and (model=='resonance' and .55 or .42)*strength or 0,.7)
 check_tint(ent.plumes.stateless_visualisations[1].animation.tint,c,prom and (model=='resonance' and .45 or .34)*strength or 0,.6)
 assert(ent.plumes.stateless_visualisations[1].period==12)
 local smoke=ent.plumes.stateless_visualisations[2];assert(smoke.animation.tint.r==.4 and smoke.animation.tint.g==.5 and smoke.animation.tint.b==.6 and smoke.animation.tint.a==.5 and smoke.period==20)
 if broken then check_tint(light.tint,c,prom and (model=='resonance' and .55 or .42)*strength or 0,1) end
 local stem=root..'complete/'..model..(prom and '-r3' or '')
 if not broken then
  local layers=ent.graphics_set.animation.layers
  assert(layers and layers[1]==body and #layers==(model=='resonance' and 2 or (prom and 3 or 2)))
  for i=1,2 do
    assert(body.filenames[i]==prefix..'thruster-'..i..'.png')
    if model~='resonance' then
      assert(layers[2].filenames[i]==root..'complete/'..model..'-overlay-'..i..'.png');exists(layers[2].filenames[i])
    end
    if prom then
      assert(layers[#layers].filenames[i]==root..'complete/resonance-r3-overlay-'..i..'.png');exists(layers[#layers].filenames[i])
    end
    assert(light.filenames[i]==stem..'-light-'..i..'.png');exists(light.filenames[i])
  end
  for i=2,#layers do
    assert(layers[i].frame_count==64 and layers[i].animation_speed==.5 and layers[i].blend_mode=='normal' and layers[i].premul_alpha)
  end
  assert(light.tint==nil and light.blend_mode=='additive' and light.draw_as_glow)
  if prom then
    assert(body.tint and body.tint.r==1 and body.tint.g==0.82 and body.tint.b==0.86)
    for i=2,#layers do assert(layers[i].tint==nil) end
  else assert(body.tint==nil) end
  assert(body.frame_count==64 and light.frame_count==64 and body.animation_speed==.5 and light.animation_speed==.5)
 else assert(not light.filenames[1]:find('/complete/'));assert(not ent.graphics_set.animation.layers) end
 for _,proto in ipairs({ent,item}) do
  assert(proto.icon==nil and #proto.icons==(prom and 3 or 2));assert(proto.icons[1].icon=='native.png');assert(proto.icons[2].icon==root..model..'-marker.png');exists(proto.icons[2].icon)
  if prom then assert(proto.icons[3].icon==root..'resonant-marker.png');exists(proto.icons[3].icon) end
 end
 assert(ent.graphics_set.working_visualisations[1].animation.filename=='pipe.png');count=count+1
end
for i,c in ipairs(p.components) do for _,r in ipairs({false,true}) do check({c.key},r) end for j=i+1,#p.components do for _,r in ipairs({false,true}) do check({c.key,p.components[j].key},r) end end end
check({},true);assert(count==21);check({p.components[1].key},false,true);check({p.components[1].key},true,true)
print('PASS: 21 shared-overlay and paired-light designs, vanilla icons, all family arrows and R3 badges, native metadata, R3 flame lookups, nozzle and plume tints, and fallback')
