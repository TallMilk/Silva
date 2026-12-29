-- Shared light, adaptive site placement, and isolation across a page barrier.
local map=require("silva-space")
local canopy=require("silva-canopy")
local function random(seed)
  return function(a,b)
    seed=seed*48271%2147483647
    local u=seed/2147483647
    return a and a+(b-a)*u or u
  end
end
local function stand(divide,n)
  local space=map.new(760)
  if divide then space.protect(365,0,25,1000) end
  space.finish()
  local sites={{x=255,base=900,h=650,r=181}}
  if n==2 then sites[2]={x=499,base=900,h=641,r=168} end
  return canopy.plan({space=space,width=760,seed=17,sites=sites,species="oak"},random)
end
local solo=stand(false,1)
local pair,links=stand(false,2)
assert(#links==1 and pair[1].cx<solo[1].cx and pair[2].age<1)
assert(pair[1].lost+pair[2].lost>0)
local apart,separated=stand(true,2)
assert(#separated==0 and apart[2].age==1 and apart[1].cx==solo[1].cx)
local function blocked(x)
  local page=map.new(760)
  page.protect(x,0,565,1000)
  page.finish()
  return assert(page.sites(1)[1])
end
assert(blocked(0).x>565 and blocked(195).x<195)
print("Neighbour competition, isolated stands and mirrored obstacles passed")
