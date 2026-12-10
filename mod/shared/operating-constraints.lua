-- E05: exact steady-state comparison. Each monotone branch is inverted
-- separately; never interpolate across the stopped/running discontinuity.
local curve=require('shared.performance-curve')
local M={modes={'fill','consumption','thrust'}}
function M.valid_mode(m) return m=='fill' or m=='consumption' or m=='thrust' end
local function finite(n) return type(n)=='number' and n==n and n~=math.huge and n~=-math.huge end
local function tol(a,b) return 1e-10*math.max(1,math.abs(a),math.abs(b)) end
function M.prepare(c,level,mode)
  if mode=='fill' or not M.valid_mode(mode) or not c then return nil end
  local a,b=c.min,c.max
  if not curve.evaluate(c,1,level) then return nil end
  local fs={0,1};local function add(f) if f>0 and f<1 then fs[#fs+1]=f end end
  add(a.fluid_volume);add(b.fluid_volume)
  local du,de=b.fluid_usage-a.fluid_usage,b.effectivity-a.effectivity
  if mode=='thrust' and du*de~=0 then
    local t=-(du*a.effectivity+de*a.fluid_usage)/(2*du*de)
    if t>0 and t<1 then add(a.fluid_volume+t*(b.fluid_volume-a.fluid_volume)) end
  end
  table.sort(fs)
  local function at(f) if f==0 then return curve.running_limit(c,level) end;return curve.evaluate(c,f,level) end
  local model={mode=mode,at=at,branches={},breaks={0},maximum=0,off=curve.evaluate(c,0,level)}
  for i=2,#fs do
    if fs[i]>fs[i-1] then
      local l,r=at(fs[i-1]),at(fs[i]);local x,y=l[mode],r[mode]
      local branch={l=l,r=r,lo=math.min(x,y),hi=math.max(x,y)}
      model.branches[#model.branches+1]=branch
      model.breaks[#model.breaks+1]=branch.lo;model.breaks[#model.breaks+1]=branch.hi
      model.maximum=math.max(model.maximum,branch.hi)
    end
  end
  table.sort(model.breaks);local unique={}
  for _,x in ipairs(model.breaks) do if #unique==0 or x>unique[#unique] then unique[#unique+1]=x end end
  model.breaks=unique;return model
end
local function better(a,b,mode)
  if not b then return true end
  local key=mode=='thrust' and 'consumption' or 'thrust'
  if math.abs(a[key]-b[key])<=tol(a[key],b[key]) then return a.fill<b.fill end
  if mode=='thrust' then return a[key]<b[key] end
  return a[key]>b[key]
end
-- allow_limit is for graph endpoints only (a right-hand limit at empty).
function M.on_branch(model,b,target,allow_limit)
  local mode=model.mode;local l,r=b.l,b.r
  if target<b.lo then
    if b.lo-target>tol(target,b.lo) then return nil end
    target=b.lo
  elseif target>b.hi then
    if target-b.hi>tol(target,b.hi) then return nil end
    target=b.hi
  end
  if l[mode]==r[mode] then
    if l.fill==0 and not allow_limit then
      local mid=model.at(r.fill/2)
      -- Constant plateau: pick a real positive fill. If the secondary
      -- objective varies, the endpoint at zero may only be a supremum.
      local key=mode=='thrust' and 'consumption' or 'thrust'
      if math.abs(mid[key]-r[key])<=tol(mid[key],r[key]) then return mid end
      if better(l,r,mode) then return nil end
      return r
    end
    return better(l,r,mode) and l or r
  end
  if target==l[mode] then return (l.fill>0 or allow_limit) and l or nil end
  if target==r[mode] then return r end
  local lo,hi=l.fill,r.fill
  if mode=='consumption' then
    return model.at(lo+(hi-lo)*(target-l[mode])/(r[mode]-l[mode]))
  end
  local increasing=r[mode]>l[mode]
  for _=1,46 do
    local mid=(lo+hi)/2;local v=model.at(mid)[mode]
    if (v<target)==increasing then lo=mid else hi=mid end
  end
  return model.at((lo+hi)/2)
end
function M.solve(model,target)
  if not model or not finite(target) or target<0 then return nil end
  if target==0 then return model.off end
  local best,chosen
  for _,b in ipairs(model.branches) do
    local p=M.on_branch(model,b,target,false)
    if p and better(p,best,model.mode) then best,chosen=p,b end
  end
  return best,chosen
end
function M.evaluate(c,level,mode,target)
  if mode=='fill' then return curve.evaluate(c,target/100,level) end
  return M.solve(M.prepare(c,level,mode),target)
end
return M
