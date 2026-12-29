-- Independent silhouettes for the botanical plate.
local paint=require("silva-paint")
local map=require("silva-space")
return function(h)
  local names={"oak","birch","spruce","willow","cherry"}
  local seeds={17,43,82,96,219}
  local palettes={"glade","honey","rain","glade","glade"}
  for i,name in ipairs(names) do
    local f="crown-"..name.."-"..h..".png"
    local file=io.open(f,"rb")
    if file then file:close() else
      local space=map.new(850)
      space.finish()
      local bytes=paint.render{height=h,width=850,space=space,woodland=false,roam=false,
        sites={{x=425,top=138,base=960,h=822,r=183}},seed=seeds[i],species=name,palette=palettes[i]}
      file=assert(io.open(f,"wb"));assert(file:write(bytes));file:close()
    end
  end
end
