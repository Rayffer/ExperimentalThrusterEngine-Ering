local M={relative_tolerance=.01,flow_absolute_tolerance=.12,thrust_absolute_tolerance=.025}
function M.close(actual,expected,absolute)
  return math.abs(actual-expected)<=math.max(absolute,M.relative_tolerance*math.abs(expected))
end
-- Factorio's physics expression consumes impulse per tick, in kN*s.
-- Displayed GN = impulse * 60 / 1e6. Keep the raw value in the report too.
function M.infer(evaluate,delta,baseline)
  local y0=evaluate(0);local y1=evaluate(100000);local y2=evaluate(200000)
  local slope=(y1-y0)/100000
  if slope<=0 or math.abs(y2-y0-2*(y1-y0))>1e-8*math.max(1,math.abs(y2-y0)) then
    return nil,"nonlinear-or-invalid-acceleration-expression"
  end
  local impulse=(delta-baseline)/slope
  return impulse*60/1000000,impulse,y0
end
function M.targets(c,peak)
  local t={0,.02,.05,.1,.25,.5,.75,.9,1}
  local function add(f) if f>=.001 and f<=1 then t[#t+1]=f end end
  for _,p in ipairs({c.min,c.max}) do add(p.fluid_volume);add(p.fluid_volume-.005);add(p.fluid_volume+.005) end
  if peak and peak.attained then add(peak.fill) end
  table.sort(t);local unique={}
  for _,f in ipairs(t) do if #unique==0 or f-unique[#unique]>1e-7 then unique[#unique+1]=f end end
  return unique
end
return M
