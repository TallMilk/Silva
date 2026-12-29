-- Geometry, clearance, mirroring and seed regression tests for texlua.
local forest,space,paint=require("silva-forest"),require("silva-space"),require("silva-paint")
local width=772.727
local function plan(right,indent)
  local s=space.new(width)
  local function block(x,y,w,h) s.protect(right and width-x-w or x,y,w,h) end
  block(206,0,width-206,245)
  block(206+indent,245,width-206-indent,224)
  block(206,469,width-206,531)
  s.finish()
  local sites,f=forest.plan(width,s,3,"auto","mixed","auto")
  assert(f.profile and f.right==right)
  assert(not select(2,forest.plan(width,s,3,"auto","mixed","adaptive")))
  return {space=s,sites=sites,forest=f,seed=17,height=298,width=width,
          palette="glade",species="mixed",water=.5}
end
local flat=plan(false,0)
local l,r=plan(false,168),plan(true,168)
assert(#flat.forest.bays==0 and #l.forest.bays==1 and #r.forest.bays==1)
assert(l.forest.edge(352)>l.forest.edge(164)+130)
assert(l.forest.trunk(352)<l.forest.trunk(164)+45)
-- Width rounds up and the centre of the last sample can fall off the sheet.
assert(math.ceil(width*.298)-.5>width*.298)
local bytes,report=paint.render(r)
assert(report[1].arcs>10 and report[1].reach>140)
assert(bytes==paint.render(plan(true,168)))
assert(bytes~=paint.render(l))
local blocked=space.new(width)
blocked.protect(0,0,width,1000)
blocked.finish()
local sites,f=forest.plan(width,blocked,3,"auto","mixed","forest")
assert(#sites==0 and not f.profile)
local footer=space.new(width)
footer.protect(156,0,width-156,730)
footer.protect(156,920,width-156,80)
footer.finish()
assert(#forest.plan(width,footer,3,"auto","mixed","forest")==0)
print("Forest margins, widening, live forks, mirror rounding, repeatability and sealed ground passed")
