local M={}
function M.known(db,force_index,name)
  return db and db[force_index] and db[force_index][name]~=nil or false
end
function M.record(db,force_index,name,design)
  local entries=db[force_index] or {}; db[force_index]=entries
  if entries[name] then return false end
  local modules={}; for i,v in ipairs(design.modules) do modules[i]=v end
  entries[name]={modules=modules,promethium=design.promethium==true}
  return true
end
function M.merge(db,source,destination)
  if source==destination or not db[source] then return end
  for name,design in pairs(db[source]) do M.record(db,destination,name,design) end
  db[source]=nil
end
return M
