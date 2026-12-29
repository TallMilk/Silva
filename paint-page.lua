-- Numeric geometry only. Never read document text as Lua or TeX source.
local function numbers(line)
  local result={}
  for value in line:gmatch("%S+") do result[#result+1]=assert(tonumber(value)) end
  return table.unpack(result)
end
local function paint(base)
  local file=assert(io.open(base..".txt","r"))
  local width,height,seed,count,water,strength=numbers(file:read("*l"))
  local species,palette=file:read("*l"),file:read("*l")
  local space=require("silva-space").new(width)
  for line in file:lines() do space.protect(numbers(line)) end
  file:close()
  space.finish()
  local sites,forest=require("silva-forest").plan(width,space,count,"auto",species,arg[3])
  if #sites==0 and not (forest and forest.profile) then print("no viable site");return end
  local bytes,stats=require("silva-paint").render{width=width,height=height,seed=seed,
    forest=forest,space=space,sites=sites,water=water,strength=strength,species=species,palette=palette}
  local out=assert(io.open(base..".png","wb"));assert(out:write(bytes));out:close()
  for i,t in ipairs(stats) do
    print(string.format("%s at %.0f,%.0f | %d segments, %d shaded buds",t.species,t.x,t.y,t.arcs,t.shaded))
  end
end
for i=1,assert(tonumber(arg[2])) do
  print(string.format("Painting page plan %d of %s",i,arg[2]))
  paint(arg[1].."/"..i)
  collectgarbage("collect")
end
