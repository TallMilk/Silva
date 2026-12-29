-- Run with texlua. No TeX document, third-party Lua modules or image files.
local space=require("silva-space")
local water=require("silva-water")
local paint=require("silva-paint")
local page=space.new(760)
page.protect(170,120,126,500)
page.protect(48,80,35,90)
page.finish()
assert(not page.clear(90,420,430,420,10))
local route=assert(page.route(90,420,430,420,10))
assert(#route>2)
for i=2,#route do
  local a,b=route[i-1],route[i]
  assert(page.clear(a[1],a[2],b[1],b[2],10))
end
local sealed=space.new(640)
sealed.protect(308,0,24,1000)
sealed.finish()
assert(not sealed.route(110,412,551,280,7))
local full=space.new(650)
full.protect(0,0,650,1000)
full.finish()
assert(#full.sites(5)==0)
print("Clear segments, detours, blocked routes and dense-page fallback passed")

local channels={{},{},{}}
for c=1,3 do
  for i=1,1600 do channels[c][i]=255 end
  for i=1,2 do for j=1,2 do channels[c][(15+i)*40+16+j]=c*32 end end
end
local function uniform() return .82 end
local function free(x,y) return 100 end
local blend,a,b=water.solve(40,40,1,channels,free,uniform,.9)
assert(a>0 and math.abs(a-b)<1e-9)
local r=blend(17,17,32,64,96)
local neighbor=blend(19,17,255,255,255)
assert(r>32 and neighbor<255)
local blocked=water.solve(40,40,1,channels,function(x,y) return x>=18 and 0 or 100 end,uniform,.9)
assert(blocked(19,17,255,255,255)==255)
print("Wet-film pigment balance, spreading and barrier passed")

local function specimen(seed,amount)
  local bytes,trees=paint.render{height=330,width=640,space=sealed,sites=sealed.sites(2),
    seed=seed,palette="glade",woodland=false,species="mixed",water=amount}
  assert(#trees==2 and trees[1].species~=trees[2].species)
  assert(trees[1].arcs>0 and trees[2].arcs>0)
  return bytes
end
local original=specimen(17,.65)
assert(original==specimen(17,.65))
assert(original~=specimen(17,0))
assert(original~=specimen(19,.65))
print("Mixed planting, repeatable PNG, wet/dry and seed variation passed")
