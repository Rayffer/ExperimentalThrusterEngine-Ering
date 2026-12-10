-- E03: read-only simulator embedded in the existing bench. Only GUI state is
-- modified. No cursor, inventory, entity, discovery, or persistent draft writes.
local curve=require('shared.performance-curve')
local research=require('shared.research')
local visibility=require('scripts.design-visibility')
local loadout=require('shared.loadout')
local catalog=require('shared.catalog-gui')
local M={name='ete-performance-simulator',fill=0.5}
local function allowed(force,db,entities,name)
  local proto=entities[name]
  return proto and proto.type=='thruster' and (name=='thruster' or visibility.can_select(force,db,name)) and true or false
end
local function quality_allowed(force,qualities,name)
  local q=qualities[name]
  return q and not q.hidden and force.is_quality_unlocked(name) and true or false
end
function M.choices(force,db,entities,qualities)
  local designs,qs={},{}
  local function add(name)
    if allowed(force,db,entities,name) then designs[#designs+1]=name end
  end
  add('thruster')
  local families,keys=catalog.families(function(n) return entities[n]~=nil end)
  for _,key in ipairs(keys) do
    local f=families[key]
    if f.standard then add(f.standard) end
    if f.resonant then add(f.resonant) end
  end
  for name in pairs(qualities) do if quality_allowed(force,qualities,name) then qs[#qs+1]=name end end
  table.sort(qs,function(a,b) local x,y=qualities[a].level,qualities[b].level; if x==y then return a<b end; return x<y end)
  return designs,qs
end
local function index(list,value)
  for i,v in ipairs(list) do if v==value then return i end end
  return 1
end
local function label(parent,name,caption)
  return parent.add{type='label',name=name,caption=caption}
end
local function text(parent,name,caption)
  local e=label(parent,name,caption); e.style.single_line=false;e.style.maximal_width=560;e.style.horizontally_squashable=true; return e
end
local function selected(panel)
  local tags=panel.tags
  return tags.designs[tags.design_index],tags.qualities[tags.quality_index]
end
-- All inputs are reauthorized from current force and prototypes before any
-- actual curve reads. No fallback values for unsupported prototype curves.
function M.preview(force,db,entities,qualities,name,q)
  if not research.is_unlocked(force) or not name or not q or not allowed(force,db,entities,name) or not quality_allowed(force,qualities,q) then return nil,'unavailable' end
  local c,err=curve.read_curve(entities[name]); if not c then return nil,err end
  return curve.evaluate(c,M.fill,qualities[q].level)
end
function M.close(frame)
  local p=frame[M.name]
  if p and p.valid then p.destroy() end
  local content=frame['ete-bench-content']; if content and content.valid then content.visible=true end
end
function M.is_open(frame)
  local p=frame and frame.valid and frame[M.name];return p and p.valid or false
end
-- Named direct-child traversal: LuaGuiElement[name] does not search descendants.
local function preview_sprite(panel)
  local body=panel['ete-sim-body']
  local preview=body and body['ete-sim-preview']
  local sprite=preview and preview['ete-sim-preview-sprite']
  return sprite and sprite.valid and sprite or nil
end
local function planet(k) return k and k:match('^[^-]+') or 'empty' end
function M.check_access(frame,force,db,entities,qualities)
  local p=frame[M.name];if not (p and p.valid) then return false end
  if not research.is_unlocked(force) then M.close(frame);return false end
  -- Saved GUIs can retain earlier drop-down, atlas, or unnamed preview layouts.
  if not (p['ete-sim-design-buttons'] and p['ete-sim-quality-buttons'] and p.tags.design_index and p.tags.quality_index and preview_sprite(p)) then M.close(frame);return false end
  -- A reset or research reversal can invalidate even an unselected entry.
  -- Drop the entire view, rather than keep previously authorized names visible.
  for _,n in ipairs(p.tags.designs) do if not allowed(force,db,entities,n) then M.close(frame);return false end end
  for _,q in ipairs(p.tags.qualities) do if not quality_allowed(force,qualities,q) then M.close(frame);return false end end
  return true
end
function M.refresh(frame,force,db,entities,qualities)
  if not M.check_access(frame,force,db,entities,qualities) then return false end
  local p=frame[M.name]
  local name,q=selected(p)
  if not name or not q then M.close(frame);return false end
  local result,err=M.preview(force,db,entities,qualities,name,q)
  if err=='unavailable' then M.close(frame);return false end
  -- Native slot buttons use the same toggled state as the catalog's quality buttons.
  for i in ipairs(p.tags.designs) do
    local button=p['ete-sim-design-buttons']['ete-sim-design-button-'..i]
    button.toggled=i==p.tags.design_index
    button.quality=q
  end
  for i in ipairs(p.tags.qualities) do
    p['ete-sim-quality-buttons']['ete-sim-quality-button-'..i].toggled=i==p.tags.quality_index
  end
  p['ete-sim-selected-quality'].caption={'ete.catalog-selected-quality',{'','[img=quality/'..q..'] ',qualities[q].localised_name}}
  local model=loadout.get_loadout({name=name})
  local body=p['ete-sim-body'];local details=body['ete-sim-details'];local metrics=p['ete-sim-metrics']
  details['ete-sim-name'].caption=entities[name].localised_name
  local sprite=preview_sprite(p)
  sprite.sprite='ete-sim-preview-'..planet(model.modules[1])..'-'..planet(model.modules[2])..'-'..(model.promethium and 'on' or 'off')
  details['ete-sim-icon'].sprite='item/'..name;details['ete-sim-icon'].quality=q
  local components={'',{'ete.sim-components'},'\n'}
  local parts={''}
  for _,k in ipairs(model.modules) do parts[#parts+1]={'','[item='..loadout.component_items[k]..'] ',{'item-name.'..loadout.component_items[k]},'\n'} end
  if model.promethium then parts[#parts+1]={'','[item='..loadout.prom_item..'] ',{'item-name.'..loadout.prom_item}} end
  if #model.modules==0 and not model.promethium then parts={'ete.sim-no-components'} end
  components[4]=parts;details['ete-sim-components'].caption=components
  metrics['ete-sim-thrust'].caption=result and {'ete.sim-thrust',string.format('%.3f',result.thrust)} or {'ete.sim-unavailable'}
  metrics['ete-sim-consumption'].caption=result and {'ete.sim-consumption',string.format('%.2f',result.consumption)} or ''
  metrics['ete-sim-efficiency'].caption=result and result.efficiency and {'ete.sim-efficiency',string.format('%.2f',result.efficiency*100)} or ''
  return true
end
-- Only accept real buttons belonging to the current panel. Never trust a
-- stale element or its tags to select an unauthorized prototype.
function M.click(frame,element,force,db,entities,qualities)
  if not (element and element.valid and M.is_open(frame)) then return false end
  local p=frame[M.name]
  local kind,i=element.name:match('^ete%-sim%-(%a+)%-button%-(%d+)$')
  if kind~='design' and kind~='quality' then return false end
  i=tonumber(i)
  local grid=p['ete-sim-'..kind..'-buttons']
  if not (grid and grid.valid and grid[element.name]==element) then return false end
  if not M.check_access(frame,force,db,entities,qualities) then return false end
  local tags=p.tags
  local entries=kind=='design' and tags.designs or tags.qualities
  if not entries[i] then return false end
  tags[kind..'_index']=i
  p.tags=tags -- LuaGuiElement.tags returns a copy.
  return M.refresh(frame,force,db,entities,qualities)
end
local function buttons(parent,kind,entries,selected_index,prototypes,quality)
  local grid=parent.add{type='table',name='ete-sim-'..kind..'-buttons',column_count=8}
  grid.style.horizontal_spacing=4;grid.style.vertical_spacing=4
  for i,name in ipairs(entries) do
    local args={type='sprite-button',name='ete-sim-'..kind..'-button-'..i,
      style='slot_button',sprite=(kind=='design' and 'item/' or 'quality/')..name,
      tooltip=prototypes[name].localised_name,toggled=i==selected_index}
    if kind=='design' then args.quality=quality end
    local button=grid.add(args);button.style.width=kind=='design' and 44 or 36;button.style.height=kind=='design' and 44 or 36
  end
  return grid
end
function M.open(frame,force,db,entities,qualities,preferred_name,preferred_quality)
  if not research.is_unlocked(force) then return false end
  local designs,qs=M.choices(force,db,entities,qualities)
  if #designs==0 or #qs==0 then return false end
  local content=frame['ete-bench-content'];if not (content and content.valid) then return false end
  M.close(frame)
  local p=frame.add{type='flow',name=M.name,direction='vertical',tags={designs=designs,qualities=qs,design_index=index(designs,preferred_name),quality_index=index(qs,preferred_quality)}}
  p.style.vertical_spacing=8;p.style.horizontally_stretchable=true
  text(p,nil,{'ete.sim-heading'}).style.font_color={0.55,0.76,0.86}
  text(p,nil,{'ete.sim-help'})
  label(p,nil,{'ete.sim-design'})
  buttons(p,'design',designs,p.tags.design_index,entities,qs[p.tags.quality_index])
  label(p,nil,{'ete.catalog-quality'})
  buttons(p,'quality',qs,p.tags.quality_index,qualities)
  label(p,'ete-sim-selected-quality','').style.font_color={0.55,0.76,0.86}
  local body=p.add{type='flow',name='ete-sim-body',direction='horizontal'};body.style.horizontal_spacing=12;body.style.vertical_align='top'
  local preview=body.add{type='frame',name='ete-sim-preview',style='inside_shallow_frame_with_padding',direction='vertical'}
  preview.style.width=226;preview.style.height=296;preview.style.padding=8;preview.style.vertically_stretchable=false
  local preview_title=preview.add{type='label',caption={'ete.sim-preview-title'}};preview_title.style.single_line=false;preview_title.style.font_color={0.55,0.76,0.86}
  local spacer_top=preview.add{type='empty-widget'};spacer_top.style.vertically_stretchable=true
  local sprite=preview.add{type='sprite',name='ete-sim-preview-sprite',sprite='ete-sim-preview-empty-empty-off'};sprite.style.width=142;sprite.style.height=296;sprite.style.horizontal_align='center'
  local spacer_bottom=preview.add{type='empty-widget'};spacer_bottom.style.vertically_stretchable=true
  local details=body.add{type='flow',name='ete-sim-details',direction='vertical'};details.style.width=320;details.style.vertical_spacing=8
  local icon=details.add{type='sprite-button',name='ete-sim-icon',style='slot_button',sprite='item/thruster'};icon.style.width=48;icon.style.height=48;icon.enabled=false
  local title=label(details,'ete-sim-name','');title.style.single_line=false;title.style.maximal_width=310;title.style.font_color={0.55,0.76,0.86}
  local parts=label(details,'ete-sim-components','');parts.style.single_line=false;parts.style.maximal_width=310
  local metrics=p.add{type='frame',name='ete-sim-metrics',direction='vertical',style='inside_shallow_frame'};metrics.style.horizontally_stretchable=true;metrics.style.padding=8
  label(metrics,nil,{'ete.sim-fixed-fill'}).style.font_color={0.55,0.76,0.86}
  label(metrics,'ete-sim-thrust','');label(metrics,'ete-sim-consumption','');label(metrics,'ete-sim-efficiency','')
  text(p,nil,{'ete.sim-assumptions'})
  p.add{type='button',name='ete-sim-back',caption={'ete.sim-back'}}
  content.visible=false
  return M.refresh(frame,force,db,entities,qualities)
end
return M
