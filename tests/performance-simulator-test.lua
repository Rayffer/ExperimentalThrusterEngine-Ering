-- Exercise real catalog and analysis handlers with strict direct-child GUI mocks.
local function element(args,parent)
 local e={valid=true,visible=true,enabled=true,children={},style={},tags={},parent=parent,player_index=parent and parent.player_index or 1}
 for k,v in pairs(args or {}) do if k~='style' then e[k]=v end end
 -- Reject direction-specific spacing properties just as LuaStyle does.
 local style_values={}
 e.style=setmetatable({}, {__index=style_values,__newindex=function(_,k,v)
   if e.type=='flow' then
     assert(not (e.direction=='horizontal' and k=='vertical_spacing'), 'HorizontalFlow rejects vertical_spacing')
     assert(not (e.direction=='vertical' and k=='horizontal_spacing'), 'VerticalFlow rejects horizontal_spacing')
   end
   if k=='stretch_image_to_widget_size' then assert(e.type=='sprite','ImageStyle required') end
   style_values[k]=v
 end})
 if e.type=='slider' then e.slider_value=e.value end
 e.add=function(a) assert(e.valid);local c=element(a,e);e.children[#e.children+1]=c;if c.name then assert(not e[c.name]);e[c.name]=c end;return c end
 e.clear=function() for i=#e.children,1,-1 do e.children[i].destroy() end end
 e.destroy=function() e.clear();e.valid=false;if parent then if e.name then parent[e.name]=nil end;for i,c in ipairs(parent.children) do if c==e then table.remove(parent.children,i);break end end end end
 if e.type=='tabbed-pane' then e.tabs={};e.add_tab=function(tab,content) assert(tab.parent==e and content.parent==e and tab.type=='tab');e.tabs[#e.tabs+1]={tab=tab,content=content} end end
 return e
end
local sim=require('scripts.performance-simulator');local catalog=require('shared.catalog-gui');local research=require('shared.research');local loadout=require('shared.loadout');local discovery=require('shared.discovery');local curve=require('shared.performance-curve')
prototypes={entity={},item={},recipe={},quality={normal={level=0,localised_name='Normal'},legendary={level=5,localised_name='Legendary'},rare={level=2,localised_name='Rare'},secret={level=3,localised_name='Secret',hidden=true}}}
local function add(mods,prom)
 local n=loadout.variant_name(mods,prom);local p={type='thruster',name=n,localised_name=n,min_performance={fluid_volume=.1,fluid_usage=.1,effectivity=1},max_performance={fluid_volume=.8,fluid_usage=2,effectivity=.51}};prototypes.entity[n]=p;prototypes.item[n]={name=n,place_result=p};return n
end
local base=add({},false);local first=add({loadout.components[1]},false);local second=add({loadout.components[2]},false);local third=add({loadout.components[3]},false);local fourth=add({loadout.components[4]},false);local core=add({},true);local secret=add({loadout.components[1]},true)
local function force(id)
 local f={index=id,technologies={},connected_players={}};for _,n in ipairs(research.technologies) do f.technologies[n]={researched=true} end
 f.set_surface_hidden=function(s,v) assert(s.valid and v==true) end;f.is_quality_unlocked=function(q) return q=='normal' or q=='legendary' or q=='secret' end;return f
end
local a,b=force(1),force(2);local db={};for _,n in ipairs({first,third,fourth,core}) do discovery.record(db,1,n,loadout.get_loadout{name=n}) end;discovery.record(db,2,second,loadout.get_loadout{name=second})
local function has(list,v) for i,n in ipairs(list) do if n==v then return i end end end
local choices=sim.choices(a,db,prototypes.entity);assert(#choices==5 and choices[1]==base and not has(choices,second) and not has(choices,secret));assert(#sim.choices(b,db,prototypes.entity)==2)
local state=sim.normalize(choices,{selected={secret,first,first,third,base,core,fourth},fill=110});assert(#state.selected==4 and not has(state.selected,secret) and state.fill==100)
assert(not sim.evaluate(a,db,prototypes.entity,prototypes.quality,second,'normal',50));assert(not sim.evaluate(a,db,prototypes.entity,prototypes.quality,base,'rare',50));assert(not sim.evaluate(a,db,prototypes.entity,prototypes.quality,base,'secret',50))
local handlers={};script={on_event=function(e,f) assert(not handlers[e],e);handlers[e]=f end,on_init=function() end,on_configuration_changed=function() end,on_nth_tick=function() end};defines={events=setmetatable({},{__index=function(_,k)return k end}),print_sound={never=0}};settings={global={}};log=function()end
storage={ete_discovered=db,ete_open_entities={},ete_confirm_ticks={}};local screen=element{};local player={index=1,force=a,gui={screen=screen},print=function()end};game={get_player=function()return player end};local test_path=debug.getinfo(1,'S').source:sub(2);local test_dir=test_path:match('^(.*[/\\])') or './';local mock=dofile(test_dir..'rendering-mock.lua');mock.forces={a,b};mock.install({[1]=player,[2]={index=2}});mock.enable_bitmap();assert(loadfile('control.lua'))()
local function frame() return screen[catalog.name] end
local function panel() return sim.panel(frame()) end
local function click(e) handlers.on_gui_click{player_index=1,element=e} end
handlers['ete-open-catalog']{player_index=1}
local f=frame();local tabs=f['ete-catalog-tabs'];assert(#tabs.tabs==2 and tabs.selected_tab_index==1 and tabs.tabs[1].content==tabs['ete-catalog-construction'] and tabs.tabs[2].content==panel());assert(player.opened==f)
local p=panel();assert(#p.tags.selected==2 and p.tags.selected[1]==base and p.tags.fill==50)
local function button(n) return panel()['ete-analysis-designs']['ete-analysis-design-'..assert(has(panel().tags.choices,n))] end
local function result_table() return panel()['ete-analysis-results'].children[1] end
local expected=curve.evaluate(assert(curve.read_curve(prototypes.entity[base])),.5,0);assert(result_table().children[8].caption==string.format('%.3f',expected.thrust));assert(result_table().children[9].caption==string.format('%.2f',expected.consumption))
-- Selection is multiple, capped at four, does not call cursor methods or close the catalog.
tabs.selected_tab_index=2
for _,n in ipairs(choices) do if #p.tags.selected<4 and not has(p.tags.selected,n) then click(button(n)) end end
assert(frame()==f and #p.tags.selected==4)
for _,n in ipairs(choices) do assert(button(n).toggled==(has(p.tags.selected,n)~=nil));if not has(p.tags.selected,n) then assert(not button(n).enabled) end end
local graph=p['ete-analysis-graph'];local renderer=require('scripts.analysis-graph');assert(graph.tags.fill==50)
local order={};for i,e in ipairs(p.children) do if e.name then order[e.name]=i end end
assert(order['ete-analysis-metrics']<order['ete-analysis-graph'] and order['ete-analysis-graph']<order['ete-analysis-fill'] and order['ete-analysis-fill']<order['ete-analysis-results'])
assert(#graph['ete-plot-legend'].children==4)
local function ctx() return storage.ete_analysis_render[1] end
local camera=graph['ete-plot-camera'];assert(camera and camera.type=='camera' and camera.style.width==renderer.width and camera.style.height==renderer.height)
assert(mock.created==1 and camera.surface_index==ctx().surface.index and ctx().surface.always_day)
player.display_scale=1.5;player.display_density_scale=1.25;handlers.on_player_display_scale_changed{player_index=1};assert(math.abs(camera.zoom-1.2)<1e-10)
player.display_density_scale=2;handlers.on_player_display_density_scale_changed{player_index=1};assert(camera.zoom==.75)
player.display_scale=1;player.display_density_scale=1;handlers.on_player_display_scale_changed{player_index=1};assert(camera.zoom==1)
local static=ctx().static[1];local old_marker=ctx().marker[1];assert(static.valid and old_marker.valid and static.kind=='draw_bitmap' and ctx().backend=='bitmap')
local s=p['ete-analysis-fill'];s.slider_value=0;handlers.on_gui_value_changed{player_index=1,element=s};assert(p.tags.fill==0 and result_table().children[8].caption=='0.000' and result_table().children[10].caption=='—')
assert(static.valid and not old_marker.valid and graph.tags.fill==0 and camera.valid)
s.slider_value=37;handlers.on_gui_value_changed{player_index=1,element=s};assert(p.tags.fill==37 and static.valid and graph.tags.fill==37)
assert(ctx().marker[1].args.dash_length>0 and #ctx().marker<=9)
local effect=p['ete-analysis-metrics']['ete-analysis-metric-efficiency'];click(effect)
assert(p.tags.metric=='efficiency' and effect.toggled and not static.valid and not camera.valid)
assert(not p['ete-analysis-metrics']['ete-analysis-metric-thrust'].toggled)
-- Separate camera ownership on shared surface, no cross-player destruction.
local other=element{player_index=2};local original_get=game.get_player
 game.get_player=function(i) if i==2 then return {index=2,display_scale=1} end return original_get(i) end
renderer.refresh(other,{{index=1,name=base,curve=assert(curve.read_curve(prototypes.entity[base]))}},'thrust','normal',0,50)
local other_state=storage.ete_analysis_render[2];assert(other_state.surface==ctx().surface and mock.created==1)
for _,o in ipairs(other_state.static) do assert(o.args.players[1]==2) end
renderer.release(2);assert(not other_state.static[1].valid and ctx().static[1].valid)
 game.get_player=original_get
local before=p.tags.selected;click(f['ete-catalog-qualities']['ete-catalog-quality-button-legendary']);assert(not f.valid and frame()['ete-catalog-tabs'].selected_tab_index==2 and panel().tags.fill==37 and frame().tags.quality=='legendary' and panel().tags.metric=='efficiency')
for i,n in ipairs(before) do assert(panel().tags.selected[i]==n and button(n).quality=='legendary') end
expected=curve.evaluate(assert(curve.read_curve(prototypes.entity[base])),.37,5);assert(result_table().children[8].caption==string.format('%.3f',expected.thrust))
-- Rebuild on revoked research: previously selected designs are filtered, not leaked.
a.technologies[research.core_technology].researched=false;click(frame().children[#frame().children]['ete-catalog-refresh']);assert(not has(panel().tags.choices,core) and not has(panel().tags.selected,core))
while #panel().tags.selected>0 do click(button(panel().tags.selected[1])) end
assert(panel()['ete-analysis-results'].children[1].caption[1]=='ete.analysis-empty' and not storage.ete_analysis_render[1])
assert(not sim.evaluate(a,db,prototypes.entity,prototypes.quality,core,'normal',50))
-- Native tips-and-tricks remains self-contained, no runtime analysis tab.
local demo=catalog.simulation_init(function(n)return prototypes.entity[n]~=nil end);assert(load(demo));assert(not demo:find('ete%-catalog%-tabs'))
-- No state writes in analysis; all real discoveries stay intact.
assert(db[1][first] and db[1][core] and not db[1][second]);assert(not player.cursor_ghost)
-- A failed or missing bitmap API falls back to native lines without losing the table.
local original_bitmap=rendering.draw_bitmap;rendering.draw_bitmap=function() error('bitmap unsupported') end
click(button(base));assert(ctx().backend=='native' and ctx().static[1].kind=='draw_rectangle')
click(button(base));assert(not ctx());rendering.draw_bitmap=nil
click(button(base));assert(ctx().backend=='native');click(button(base));assert(not ctx())
rendering.draw_bitmap=original_bitmap
-- Render errors leave the catalog usable and do not leak allocated objects.
local saved=rendering.draw_line;rendering.draw_line=function() error('mock renderer failure') end
click(button(base));assert(panel()['ete-analysis-graph'].children[1].caption[1]=='ete.analysis-render-error' and not storage.ete_analysis_render[1]);rendering.draw_line=saved
click(button(base));click(button(base));assert(storage.ete_analysis_render[1]);local last=storage.ete_analysis_render[1].static[1]
handlers.on_player_left_game{player_index=1};assert(not frame() and not last.valid and not storage.ete_analysis_render[1]);handlers['ete-open-catalog']{player_index=1}
local current=storage.ete_analysis_render[1];handlers.on_gui_closed{player_index=1,element=frame()};assert(not frame() and not current.static[1].valid and not storage.ete_analysis_render[1]);handlers['ete-open-catalog']{player_index=1}
-- A same-version update can retain the retired bench or pre-E04 catalog.
frame().destroy();local old=screen.add{name=catalog.name};local oldtabs=old.add{name='ete-catalog-tabs'};local oldpanel=oldtabs.add{name=sim.name};oldpanel.add{name='ete-analysis-graph'};local bench=screen.add{name='ete-thruster-engineering'}
bench.add{name='ete-bench-content',visible=false};bench.add{name='ete-performance-simulator'};player.opened=bench
storage.ete_confirm_ticks[1]=7
handlers['ete-confirm-gui']{player_index=1,tick=9};assert(storage.ete_confirm_ticks[1]==7)
handlers.on_player_joined_game{player_index=1};assert(not old.valid and not bench.valid and not storage.ete_confirm_ticks[1])
print('PASS: camera, metric switching, marker-only updates, GUI/DPI scale, shared-surface isolation, cleanup on close/disconnect, rendering-error recovery, native tabs, selection/quality/research and unchanged demo')
