-- Exercise real catalog and analysis handlers with strict direct-child GUI mocks.
local function element(args,parent)
 local e={valid=true,visible=true,enabled=true,children={},style={},tags={},parent=parent,player_index=parent and parent.player_index or 1}
 for k,v in pairs(args or {}) do if k~='style' then e[k]=v end end
 -- Reject direction-specific spacing properties just as LuaStyle does.
 local style_values={}
 e.style=setmetatable({}, {__index=style_values,__newindex=function(_,k,v)
   if k=='vertical_spacing' then assert(e.type=='table' or e.type=='tabbed-pane' or (e.type=='flow' and e.direction~='horizontal'), 'Unsupported vertical_spacing for '..tostring(e.type)) end
   if k=='horizontal_spacing' then assert(e.type=='table' or (e.type=='flow' and e.direction~='vertical'), 'Unsupported horizontal_spacing for '..tostring(e.type)) end
   if e.type=='flow' then
     assert(not (e.direction=='horizontal' and k=='vertical_spacing'), 'HorizontalFlow rejects vertical_spacing')
     assert(not (e.direction=='vertical' and k=='horizontal_spacing'), 'VerticalFlow rejects horizontal_spacing')
   end
   if k=='stretch_image_to_widget_size' then assert(e.type=='sprite','ImageStyle required') end
   style_values[k]=v
 end})
 if e.type=='slider' then
   e.slider_value=e.value
   e.get_slider_maximum=function() return e.maximum_value end
   e.get_slider_value_step=function() return e.value_step end
   e.set_slider_value_step=function(v) assert(v>0 and v<=e.maximum_value-e.minimum_value);e.value_step=v end
   e.set_slider_minimum_maximum=function(a,b) assert(b>a and e.value_step<=b-a);e.minimum_value=a;e.maximum_value=b;e.slider_value=math.max(a,math.min(b,e.slider_value)) end
 end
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
local f=frame();local tabs=f['ete-catalog-tabs'];assert(#tabs.tabs==2 and tabs.selected_tab_index==1 and tabs.tabs[1].content==tabs['ete-catalog-construction-scroll'] and tabs.tabs[2].content==tabs['ete-catalog-analysis-scroll'] and panel().parent==tabs.tabs[2].content);assert(player.opened==f)
local p=panel();assert(#p.tags.selected==2 and p.tags.selected[1]==base and p.tags.fill==50)
local function button(n) return panel()['ete-analysis-designs']['ete-analysis-design-'..assert(has(panel().tags.choices,n))] end
local controls=require('shared.analysis-controls')
local function result_table() return panel()['ete-analysis-footer']['ete-analysis-results'].children[1] end
local expected=curve.evaluate(assert(curve.read_curve(prototypes.entity[base])),.5,0);assert(result_table().children[8].caption==string.format('%.3f',expected.thrust));assert(result_table().children[9].caption==string.format('%.2f',expected.consumption))
-- Selection is multiple, capped at four, does not call cursor methods or close the catalog.
tabs.selected_tab_index=2
for _,n in ipairs(choices) do if #p.tags.selected<4 and not has(p.tags.selected,n) then click(button(n)) end end
assert(frame()==f and #p.tags.selected==4)
for _,n in ipairs(choices) do assert(button(n).toggled==(has(p.tags.selected,n)~=nil));if not has(p.tags.selected,n) then assert(not button(n).enabled) end end
local graph=p['ete-analysis-graph'];local renderer=require('scripts.analysis-graph');assert(graph.tags.fill==50)
local order={};for i,e in ipairs(p.children) do if e.name then order[e.name]=i end end
assert(order['ete-analysis-groups']<order['ete-analysis-graph'] and order['ete-analysis-graph']<order['ete-analysis-fill'] and order['ete-analysis-fill']<order['ete-analysis-footer'])
assert(not graph['ete-plot-legend'] and p['ete-analysis-counts'].column_count==4 and #p['ete-analysis-counts'].children==4)
for i=1,4 do local card=p['ete-analysis-counts']['ete-array-slot-'..i];assert(card.type=='frame' and card.visible);local row=card['ete-array-controls'];assert(row.style.top_margin==3 and row.style.bottom_margin==4 and card.style.padding[1]==6 and card.style.padding[3]==6);if i>#p.tags.selected then assert(not row['ete-array-count-input-'..i].enabled and not row['ete-analysis-count-plus-'..i].enabled and not row['ete-analysis-count-minus-'..i].enabled) end end
local function ctx() return storage.ete_analysis_render[1] end
local camera=graph['ete-plot-camera'];assert(camera and camera.type=='camera' and camera.style.width==renderer.width and camera.style.height==renderer.height)
assert(mock.created==1 and camera.surface_index==ctx().surface.index and ctx().surface.always_day)
player.display_scale=1.5;player.display_density_scale=1.25;handlers.on_player_display_scale_changed{player_index=1};assert(math.abs(camera.zoom-1.2)<1e-10)
player.display_density_scale=2;handlers.on_player_display_density_scale_changed{player_index=1};assert(camera.zoom==.75)
player.display_scale=1;player.display_density_scale=1;handlers.on_player_display_scale_changed{player_index=1};assert(camera.zoom==1)
player.display_resolution={width=1280,height=720};handlers.on_player_display_resolution_changed{player_index=1}
assert(tabs['ete-catalog-analysis-scroll'].style.maximal_height==520 and tabs['ete-catalog-construction-scroll'].style.maximal_height==520)
assert(tabs['ete-catalog-analysis-scroll'].vertical_scroll_policy=='auto' and tabs['ete-catalog-analysis-scroll'].horizontal_scroll_policy=='auto')
player.display_scale=2;handlers.on_player_display_scale_changed{player_index=1}
assert(tabs['ete-catalog-analysis-scroll'].style.width==576 and tabs['ete-catalog-analysis-scroll'].style.maximal_height==160)
assert(camera.valid and camera.style.width==renderer.width)
player.display_resolution={width=1920,height=1080};player.display_scale=1;handlers.on_player_display_scale_changed{player_index=1}
assert(tabs['ete-catalog-analysis-scroll'].style.maximal_height==880 and tabs['ete-catalog-analysis-scroll'].style.width==720)
local static=ctx().static[1];local old_marker=ctx().marker[1];assert(static.valid and old_marker.valid and static.kind=='draw_bitmap' and ctx().backend=='bitmap')
local s=p['ete-analysis-fill'];s.slider_value=0;handlers.on_gui_value_changed{player_index=1,element=s};assert(p.tags.fill==0 and result_table().children[8].caption=='0.000' and result_table().children[10].caption=='—')
assert(static.valid and not old_marker.valid and graph.tags.fill==0 and camera.valid)
s.slider_value=37;handlers.on_gui_value_changed{player_index=1,element=s};assert(p.tags.fill==37 and static.valid and graph.tags.fill==37)
assert(ctx().marker[1].args.dash_length>0 and #ctx().marker<=9)
local effect=controls.mode_row(p,'metrics')['ete-analysis-metric-efficiency'];click(effect)
assert(p.tags.metric=='efficiency' and effect.toggled and not static.valid and not camera.valid)
assert(not controls.mode_row(p,'metrics')['ete-analysis-metric-thrust'].toggled)
-- E05: real mode dispatch, physical slider units, exact inverse results and
-- static bitmap reuse. Keep the saved fill independent of the constraint.
local function mode(m) click(controls.mode_row(panel(),'modes')['ete-analysis-mode-'..m]) end
mode('consumption');assert(p.tags.mode=='consumption' and p.tags.metric=='thrust' and p.tags.fill==37)
assert(controls.mode_row(p,'modes')['ete-analysis-mode-consumption'].toggled and not controls.mode_row(p,'metrics')['ete-analysis-metric-consumption'].visible and controls.mode_row(p,'metrics')['ete-analysis-metric-fill'].visible)
assert(s.get_slider_maximum()>=120 and result_table().column_count==7 and ctx().mode=='consumption' and ctx().backend=='bitmap')
s.slider_value=40;handlers.on_gui_value_changed{player_index=1,element=s}
local flow_static=ctx().static[1];local flow_marker=ctx().marker[1]
s.slider_value=60;handlers.on_gui_value_changed{player_index=1,element=s}
local result=assert(sim.evaluate(a,db,prototypes.entity,prototypes.quality,base,'normal',p.tags.consumption,'consumption'))
assert(result_table().children[9].caption==string.format('%.3f',result.thrust) and result_table().children[10].caption=='60.00')
assert(result_table().children[14].caption==string.format('%.2f',result.fill*100)..'%')
assert(flow_static.valid and not flow_marker.valid and ctx().static[1]==flow_static)
s.slider_value=1;handlers.on_gui_value_changed{player_index=1,element=s};assert(result_table().children[9].caption=='—' and #ctx().marker==1 and flow_static.valid)
click(controls.mode_row(p,'metrics')['ete-analysis-metric-fill']);assert(p.tags.metric=='fill' and not flow_static.valid)
mode('thrust');assert(p.tags.mode=='thrust' and p.tags.metric=='consumption' and p.tags.fill==37)
s.slider_value=6;handlers.on_gui_value_changed{player_index=1,element=s}
local target=p.tags.thrust;local inverse=assert(sim.evaluate(a,db,prototypes.entity,prototypes.quality,base,'normal',target,'thrust'))
assert(result_table().children[9].caption==string.format('%.3f',target) and result_table().children[10].caption==string.format('%.2f',inverse.consumption))
local peak_static=ctx().static[1];s.slider_value=s.get_slider_maximum();handlers.on_gui_value_changed{player_index=1,element=s};assert(result_table().children[9].caption=='—' and peak_static.valid)
-- Quality rebuild retains the physical constraint when possible and mode.
s.slider_value=6;handlers.on_gui_value_changed{player_index=1,element=s}
click(f['ete-catalog-qualities']['ete-catalog-quality-button-legendary']);assert(panel().tags.mode=='thrust' and panel().tags.metric=='consumption' and math.abs(panel().tags.thrust-6)<.02 and panel().tags.fill==37)
click(frame()['ete-catalog-qualities']['ete-catalog-quality-button-normal']);f=frame();p=panel();tabs=f['ete-catalog-tabs'];graph=p['ete-analysis-graph'];s=p['ete-analysis-fill']
mode('fill');assert(p.tags.mode=='fill' and p.tags.fill==37 and s.get_slider_maximum()==100 and s.get_slider_value_step()==1 and result_table().column_count==6)
click(controls.mode_row(p,'metrics')['ete-analysis-metric-efficiency'])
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
assert(panel()['ete-analysis-footer']['ete-analysis-results'].children[1].caption[1]=='ete.analysis-empty' and not storage.ete_analysis_render[1])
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
-- E05 UX: preferences survive GUI teardown, save-state reuse and reconnect.
local function assert_axes(mode,metric)
  local g=panel()['ete-analysis-graph']
  assert(g['ete-plot-y-title'].caption[1]=='ete.analysis-axis-y' and g['ete-plot-y-title'].caption[2][1]=='ete.analysis-graph-y-'..metric)
  assert(g['ete-plot-x-title'].caption[1]=='ete.analysis-axis-x' and g['ete-plot-x-title'].caption[2][1]=='ete.analysis-graph-x-'..mode)
  assert(not g['ete-plot-legend-title'] and not g['ete-plot-legend'])
  for i,name in ipairs(panel().tags.selected) do local card=panel()['ete-analysis-counts']['ete-array-slot-'..i];assert(card['ete-array-name'].caption[3]==prototypes.entity[name].localised_name and card['ete-array-name'].caption[2]:find('━━',1,true)) end
  local order={};for j,e in ipairs(g.children) do order[e.name or j]=j end
  assert(order['ete-plot-y-title']<order['ete-plot-camera'] and order['ete-plot-x-title']>order['ete-plot-camera'])
end
-- Choose a non-default configuration; store all three independent targets.
if not has(panel().tags.selected,first) then click(button(first)) end
mode('fill');s=panel()['ete-analysis-fill'];s.slider_value=43;handlers.on_gui_value_changed{player_index=1,element=s};assert_axes('fill','thrust')
mode('consumption');s=panel()['ete-analysis-fill'];s.slider_value=60;handlers.on_gui_value_changed{player_index=1,element=s};assert_axes('consumption','thrust')
mode('thrust');s=panel()['ete-analysis-fill'];s.slider_value=5;handlers.on_gui_value_changed{player_index=1,element=s}
click(controls.mode_row(panel(),'metrics')['ete-analysis-metric-fill']);assert_axes('thrust','fill')
local function tab(n) local t=frame()['ete-catalog-tabs'];t.selected_tab_index=n;handlers.on_gui_selected_tab_changed{player_index=1,element=t} end
tab(2)
local prefs=storage.ete_catalog_preferences[1]
assert(prefs.mode=='thrust' and prefs.metric=='fill' and prefs.tab==2 and prefs.fill==43 and math.abs(prefs.consumption-60)<.1 and math.abs(prefs.thrust-5)<.1)
assert(not prefs.choices and not prefs.layout and has(prefs.selected,first))
local old_plot=ctx().static[1];handlers.on_gui_closed{player_index=1,element=frame()};assert(not old_plot.valid)
handlers['ete-open-catalog']{player_index=1}
assert(frame()['ete-catalog-tabs'].selected_tab_index==2 and frame().tags.quality=='legendary')
assert(panel().tags.mode==prefs.mode and panel().tags.metric==prefs.metric and panel().tags.fill==prefs.fill and panel().tags.consumption==prefs.consumption and math.abs(panel().tags.thrust-prefs.thrust)<1e-8)
for i,n in ipairs(prefs.selected) do assert(panel().tags.selected[i]==n) end
assert_axes('thrust','fill')
-- A second player must not pick up player 1's settings.
local player2={index=2,force=b,gui={screen=element{player_index=2}},print=function()end}
game.get_player=function(i) if i==2 then return player2 end return original_get(i) end
handlers['ete-open-catalog']{player_index=2}
local p2=sim.panel(player2.gui.screen[catalog.name]);assert(p2.tags.mode=='fill' and p2.tags.fill==50 and not has(p2.tags.selected,first))
assert(storage.ete_catalog_preferences[2]~=storage.ete_catalog_preferences[1]);handlers.on_player_left_game{player_index=2};handlers.on_player_removed{player_index=2};assert(not storage.ete_catalog_preferences[2] and storage.ete_catalog_preferences[1]);game.get_player=original_get
-- Force change revalidates remembered discoveries and quality before displaying.
handlers.on_player_left_game{player_index=1};player.force=b;local unlock=b.is_quality_unlocked;b.is_quality_unlocked=function(q) return q=='normal' end
handlers['ete-open-catalog']{player_index=1};assert(not has(panel().tags.selected,first) and frame().tags.quality=='normal');assert(panel().tags.mode=='thrust')
while #panel().tags.selected>0 do click(button(panel().tags.selected[1])) end
tab(1);handlers.on_player_left_game{player_index=1};handlers['ete-open-catalog']{player_index=1};assert(#panel().tags.selected==0 and frame()['ete-catalog-tabs'].selected_tab_index==1)
player.force=a;b.is_quality_unlocked=unlock
print('PASS: remembered per-player tab, selected designs, quality, metric, independent targets, empty selection, force/quality revalidation, removal, explicit X/Y axes and legend')
-- E06: counts affect only the compared arrays and survive a reopened catalog.
handlers.on_player_left_game{player_index=1};handlers['ete-open-catalog']{player_index=1}
click(button(base));click(button(first));mode('fill')
local function count_button(i,direction) return panel()['ete-analysis-counts']['ete-array-slot-'..i]['ete-array-controls']['ete-analysis-count-'..direction..'-'..i] end
local function count_click(i,direction,shift) handlers.on_gui_click{player_index=1,element=count_button(i,direction),shift=shift} end
local initial_bitmap=ctx().static[1]
count_click(1,'plus',true);assert(panel().tags.counts[base]==11 and not initial_bitmap.valid)
for i=1,3 do count_click(1,'minus') end
for i=1,3 do count_click(2,'plus') end
assert(panel().tags.counts[base]==8 and panel().tags.counts[first]==4)
assert(panel()['ete-analysis-counts']['ete-array-slot-1']['ete-array-controls']['ete-array-count-input-1'].text=='8')
assert(storage.ete_catalog_preferences[1].counts[base]==8)
local target=panel().tags.fill;local p0=curve.evaluate(assert(curve.read_curve(prototypes.entity[base])),target/100,0)
assert(result_table().children[8].caption==string.format('%.3f',p0.thrust*8))
assert(result_table().children[9].caption==string.format('%.2f',p0.consumption*8))
local bmap=ctx().static[1];s=panel()['ete-analysis-fill'];s.slider_value=50;handlers.on_gui_value_changed{player_index=1,element=s};assert(bmap.valid)
mode('consumption');s=panel()['ete-analysis-fill'];s.slider_value=480;handlers.on_gui_value_changed{player_index=1,element=s}
assert(result_table().children[10].caption==string.format('%.2f',panel().tags.consumption))
mode('thrust');s=panel()['ete-analysis-fill'];s.slider_value=30;handlers.on_gui_value_changed{player_index=1,element=s}
assert(result_table().children[10].caption~='—')
click(button(first));click(button(first));assert(panel().tags.counts[first]==4)
handlers.on_gui_closed{player_index=1,element=frame()};handlers['ete-open-catalog']{player_index=1}
assert(panel().tags.counts[base]==8 and panel().tags.counts[first]==4)
for i=1,7 do count_click(1,'plus',true) end
assert(panel().tags.counts[base]==78 and count_button(1,'plus').enabled)
local function count_field(i) return panel()['ete-analysis-counts']['ete-array-slot-'..i]['ete-array-controls']['ete-array-count-input-'..i] end
local function enter_count(i,text) local e=count_field(i);e.text=text;handlers.on_gui_confirmed{player_index=1,element=e} end
enter_count(1,'10000');assert(panel().tags.counts[base]==10000 and count_field(1).text=='10000')
count_click(1,'plus',true);assert(panel().tags.counts[base]==10010)
count_click(1,'minus',true);assert(panel().tags.counts[base]==10000)
for _,v in ipairs({'','0','-1','1.5','9007199254740992','1e9'}) do enter_count(1,v);assert(panel().tags.counts[base]==10000 and count_field(1).text=='10000') end
assert(storage.ete_catalog_preferences[1].counts[base]==10000)
handlers.on_gui_closed{player_index=1,element=frame()};handlers['ete-open-catalog']{player_index=1}
assert(panel().tags.counts[base]==10000 and count_field(1).text=='10000')
enter_count(1,'9007199254740991');assert(panel().tags.counts[base]==9007199254740991 and not count_button(1,'plus').enabled and not count_button(1,'plusbig'))
assert(ctx().backend=='bitmap')
mode('consumption');assert(panel()['ete-analysis-fill'].get_slider_maximum()>1e17 and ctx().backend=='bitmap')
mode('thrust');assert(panel()['ete-analysis-fill'].get_slider_maximum()>1e16 and ctx().backend=='bitmap')
count_click(1,'minus',true);assert(panel().tags.counts[base]==9007199254740981)
enter_count(1,'1');assert(panel().tags.counts[base]==nil and not count_button(1,'minus').enabled)

local norm=sim.normalize({base},{selected={base,first},counts={[base]=999,[first]=4}})
assert(norm.counts[base]==999 and not norm.counts[first])
assert(count_field(1).style.font=='default-bold' and count_field(1).style.font_color[1]<.2)
assert(count_button(1,'plus').tooltip[1]=='ete.analysis-array-plus' and count_button(1,'minus').tooltip[1]=='ete.analysis-array-minus')
assert(not count_button(1,'plusbig') and not count_button(1,'minusbig'))
print('PASS: compact count legend, viewport resizing, no redundant big step buttons and high-contrast field')
print('PASS: per-array controls, shift increments, array totals, render cache, inverse modes, count persistence, bounds and authorization')
-- A same-version update can retain the retired bench or pre-E04 catalog.
frame().destroy();local old=screen.add{name=catalog.name};local oldtabs=old.add{name='ete-catalog-tabs'};local oldpanel=oldtabs.add{name=sim.name};oldpanel.add{name='ete-analysis-graph'};local bench=screen.add{name='ete-thruster-engineering'}
bench.add{name='ete-bench-content',visible=false};bench.add{name='ete-performance-simulator'};player.opened=bench
storage.ete_confirm_ticks[1]=7
handlers['ete-confirm-gui']{player_index=1,tick=9};assert(storage.ete_confirm_ticks[1]==7)
handlers.on_player_joined_game{player_index=1};assert(not old.valid and not bench.valid and not storage.ete_confirm_ticks[1])
print('PASS: camera, metric switching, marker-only updates, GUI/DPI scale, shared-surface isolation, cleanup on close/disconnect, rendering-error recovery, native tabs, selection/quality/research and unchanged demo')

-- Third-party prototypes: use the actual entity type, deterministic order,
-- not the placing-item name; preserve hidden and ETE discovery restrictions.
local ext={type='thruster',name='other-mod-thruster',localised_name='Other mod thruster',min_performance={fluid_volume=.1,fluid_usage=.2,effectivity=1},max_performance={fluid_volume=.8,fluid_usage=3,effectivity=.6}}
prototypes.entity[ext.name]=ext
prototypes.entity['another-thruster']={type='thruster',localised_name='Another'}
prototypes.entity['hidden-thruster']={type='thruster',hidden=true}
prototypes.entity['internal-thruster']={type='thruster',hidden_in_factoriopedia=true}
prototypes.entity['not-a-thruster']={type='assembling-machine'}
local filtered_calls=0
prototypes.get_entity_filtered=function(filters)
 assert(filters[1].filter=='type' and filters[1].type=='thruster');filtered_calls=filtered_calls+1
 local r={};for n,pr in pairs(prototypes.entity) do if pr.type=='thruster' then r[n]=pr end end;return r
end
local cs=sim.choices(a,db,prototypes.entity)
assert(cs[#cs-1]=='another-thruster' and cs[#cs]==ext.name and filtered_calls==1)
assert(not has(cs,'hidden-thruster') and not has(cs,'internal-thruster') and not has(cs,second) and not has(cs,secret))
local external=assert(sim.evaluate(a,db,prototypes.entity,prototypes.quality,ext.name,'normal',50,'fill',3))
assert(external.thrust>0)
assert(not sim.evaluate(a,db,prototypes.entity,prototypes.quality,'another-thruster','normal',50))
local test_panel=element{type='flow',direction='vertical'}
assert(sim.build(test_panel,a,db,prototypes.entity,prototypes.quality,'normal',{selected={ext.name,'another-thruster'}}))
local exgrid=test_panel['ete-analysis-designs']
assert(exgrid.column_count==16 and exgrid.style.horizontal_spacing==exgrid.style.vertical_spacing)
assert(exgrid['ete-analysis-design-'..assert(has(test_panel.tags.choices,ext.name))].sprite=='entity/'..ext.name)
assert(test_panel['ete-analysis-counts']['ete-array-slot-1']['ete-array-controls']['ete-array-icon'].sprite=='entity/'..ext.name)
assert(test_panel['ete-analysis-counts']['ete-array-slot-4'].visible)
assert(test_panel['ete-analysis-graph'].style.width==test_panel['ete-analysis-fill'].style.width)
assert(renderer.bounds.left==renderer.width-renderer.bounds.right)
assert(test_panel['ete-analysis-footer']['ete-analysis-summary']['ete-analysis-mode-note'].caption[1]=='ete.analysis-short-note-fill')
assert(controls.mode_row(test_panel,'modes') and controls.mode_row(test_panel,'metrics'))
print('PASS: external thrusters, hidden exclusions, entity sprites, stable 16-column wrapping, equal graph margins and grouped controls')
