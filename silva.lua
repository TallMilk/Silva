-- Silva | shipout layout for left-to-right portrait documents
-- The box traversal and margin geometry are adapted from Kevin Raymond's
-- Florilegium, florilegium.lua (MIT, see FLORILEGIUM-LICENSE). All distances here are sp.
local paint=require("silva-paint")
local M={}
local min,max,floor,ceil=math.min,math.max,math.floor,math.ceil
local H,V,G,K,R,T,D= node.id("hlist"),node.id("vlist"),node.id("glue"),
  node.id("kern"),node.id("rule"),node.id("glyph"),node.id("disc")
local inch=72.27*65536
local function walk(head,parent,x,y,vertical,protect)
  for n in node.traverse(head) do
    local id=n.id
    if id==H or id==V then
      if vertical then
        local base=y+n.height
        if n.list then walk(n.list,n,x+n.shift,id==V and y or base,id==V,protect) end
        y=base+n.depth
      else
        local base=y+n.shift
        if n.list then walk(n.list,n,x,id==V and base-n.height or base,id==V,protect) end
        x=x+n.width
      end
    elseif id==G or id==K then
      local advance=id==G and node.effective_glue(n,parent) or n.kern
      if id==G and n.leader then
        if vertical then protect(x,y,parent.width,advance)
        else protect(x,y-parent.height,advance,parent.height+parent.depth) end
      end
      if vertical then y=y+advance else x=x+advance end
    elseif id==R or id==T then
      local w,h,d=n.width,n.height,n.depth
      if w<0 then w=parent.width end
      if h<0 then h=parent.height end
      if d<0 then d=parent.depth end
      protect(x+(n.xoffset or 0),(vertical and y or y-h)-(n.yoffset or 0),w,h+d)
      if vertical then y=y+h+d else x=x+w end
    elseif not vertical then
      local w,h,d=node.dimensions(n,n.next)
      if id==D or (w>0 and h+d>0) then protect(x,y-h,w,h+d) end
      x=x+w
    end
  end
end
local pending
local function number(value,low,high,integer)
  local v=tonumber(value)
  assert(v and v>=low and v<=high and (not integer or v==floor(v)),
    "Invalid Silva option "..tostring(value).." (expected "..low.." to "..high..")")
  return v
end
local function log(s) texio.write_nl("term and log","Silva: "..s) end
function M.plan(box,o)
  pending=nil
  local b=tex.box[box]
  local W,Ht=tex.dimen.paperwidth,tex.dimen.paperheight
  local left,right=0,0
  if o.layout=='classic' then
    left=inch+tex.hoffset+tex.dimen[o.even and 'evensidemargin' or 'oddsidemargin']
    right=W-left-tex.dimen.textwidth
  end
  assert(o.side=="left" or o.side=="right" or o.side=="auto","Silva side must be left, right or auto")
  local flip=o.side=="right" or (o.layout=="classic" and o.side=="auto" and right>left+65536)
  local clearance=number(o.clearance,0,Ht,false)
  local available=(flip and right or left)-clearance
  local adaptive=o.layout=="adaptive" or o.layout=="auto" or o.layout=="forest"
  assert(adaptive or o.layout=="classic","Expected layout auto, forest, adaptive or classic")
  if not adaptive and available<.43*inch then log("Insufficient space, skipping page "..o.page); return end
  local height=min(3600,floor(Ht/inch*number(o.dpi,72,300,true)+.5))
  local scale=adaptive and 1 or min(1.35,available/Ht*1000/211)
  local unit=Ht*scale/1000
  local width=min(504,floor(W/unit*.91))
  local space,sites,mask,forest
  local trees=number(o.trees,1,6,true)
  local water=number(o.water,0,1,false)
  if adaptive then
    unit=Ht/1000
    width=W/unit
    space=require("silva-space").new(width)
  end
  local profile={}
  local seen=false
  for j=0,1000 do profile[j]=width end
  local function protect(x,y,w,h)
    if w<=0 or h<=0 then return end
    seen=true
    if adaptive then
      space.protect(((flip and (W-x-w) or x)-clearance)/unit,(y-clearance)/unit,
        (w+2*clearance)/unit,(h+2*clearance)/unit)
      return
    end
    local space=((flip and (W-x-w) or x)-clearance)/unit
    for j=max(0,floor((y-clearance)*1000/Ht)-1),min(1000,ceil((y+h+clearance)*1000/Ht)+1) do
      profile[j]=min(profile[j],max(0,floor(space)))
    end
  end
  walk(b.list,b,inch+tex.hoffset,inch+tex.voffset,b.id==V,protect)
  if not seen then return end
  if adaptive then
    mask=space.finish()
    sites,forest=require("silva-forest").plan(width,space,trees,o.side,o.species,o.layout)
    if #sites==0 and not (forest and forest.profile) then log("No planting site on page "..o.page);return end
  else
    -- A branch can spread into a large gap, but cannot abruptly jut between lines.
    local function spread(x) return x<185 and 1 or 4 end
    for j=1,1000 do profile[j]=min(profile[j],profile[j-1]+spread(profile[j-1])) end
    for j=999,0,-1 do profile[j]=min(profile[j],profile[j+1]+spread(profile[j+1])) end
  end
  local seed=number(o.seed,0,2147483646,true)+(o.page-1)*number(o.step,0,1000000,true)
  local strength=number(o.strength,0,1,false)
  if strength==0 then return end
  assert(paint.palettes[o.palette],"Unknown Silva palette: "..o.palette)
  local revision="silva-0.4.1"
  local key=table.concat({revision,o.layout,o.side,mask or "classic",o.species,trees,water,seed,o.palette,height,width,tostring(flip),strength,table.concat(profile,",",0,1000)},":")
  local filename="silva-"..md5.sumhexa(key)..".png"
  local f=io.open(filename,"rb")
  if f then
    f:close()
  else
    log("Painting "..o.palette.." seed "..seed.." at "..height.." px")
    local bytes,stats=paint.render{forest=forest,space=space,sites=sites,species=o.species,water=water,height=height,width=width,seed=seed,palette=o.palette,flip=flip,
      strength=strength,limit=function(y) local j=floor(y); return profile[j]+(y-j)*(profile[j+1]-profile[j]) end}
    for _,tree in ipairs(stats or {}) do
      log(string.format("%s at (%.0f,%.0f), %d limbs, %d routed, %.0f reach",tree.species,
        tree.x,tree.y,tree.arcs,tree.detours,tree.reach))
    end
    f=assert(io.open(filename,"wb")); assert(f:write(bytes)); assert(f:close())
  end
  local image=img.scan{filename=filename}
  image.width=adaptive and W or floor(width*unit); image.height=Ht; image.depth=0
  pending={image=image,x=flip and W-image.width or 0}
end
local function literal(s)
  local n=node.new("whatsit","pdf_literal")
  n.mode=1; n.data=s; node.write(n)
end
function M.place()
  if not pending then return end
  local k=node.new("kern")
  k.kern=pending.x; node.write(k)
  literal("/Artifact BMC")
  img.write(pending.image)
  literal("EMC")
  pending=nil
end
return M
