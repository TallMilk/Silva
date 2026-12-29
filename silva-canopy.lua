-- Crowns share the same field of light. Each sampled opening belongs to the
-- nearest viable crown in normalized crown coordinates. Retain small gaps
-- on disputed boundaries, then aggregate the surviving shoots into forks.
local M={}
local min,max,abs,sqrt,cos,sin,pi=math.min,math.max,math.abs,math.sqrt,math.cos,math.sin,math.pi
local traits={
  oak={spread=.413,base=.38,depth=.56,girth=.022},
  cherry={spread=.385,base=.39,depth=.51,girth=.017},
  birch={spread=.28,base=.32,depth=.64,girth=.010},
  willow={spread=.36,base=.57,depth=.41,girth=.022},
  spruce={spread=.235,base=.16,depth=.82,girth=.014}
}
local function sq(a) return a*a end
local function distance(t,x,y)
  local u=(y-t.cy)/t.ry
  local span=t.rx
  if t.name=="spruce" then span=span*max(.11,.64+.46*u) end
  return sq((x-t.cx)/span)+u*u
end
function M.plan(o,random,names)
  local field=o.space
  local trees,links={},{}
  for i,p in ipairs(o.sites) do
    local name=o.species or "mixed"
    if name=="mixed" then name=names[1+(o.seed+i*3)%#names] end
    local style=assert(traits[name],"Unknown Silva species: "..name)
    local G=random(o.seed+100003*i+4009)
    local age=1
    for j,q in ipairs(trees) do
      if abs(p.base-q.site.base)<.23*min(p.h,q.h) and abs(p.x-q.x)<(p.r+q.site.r)*1.6
        and field.clear(p.x,p.base-9,q.x,q.site.base-9,5) then
        links[#links+1]={j,i}
        age=G(.69,.94)
      end
    end
    local h=p.h*age
    local rx=min(style.spread*h,p.r*1.48)
    local ry=h*style.depth*.46
    local y=p.base-.064*p.h
    local wind=.075*sin(o.seed*1.391)
    local lean=(p.bias or 0)*.32+wind+G(-.13,.13)
    trees[i]={x=p.x,y=y,h=h,rx=rx,ry=ry,cy=y-.89*h+ry,
      cx=p.x+lean*rx,age=age,style=style,name=name,site=p,G=G,targets={},lost=0}
  end
  -- A close neighbour shades the inward side. Apply the displacements
  -- simultaneously so one plant cannot inherit another's updated geometry.
  local shifts={}
  for i,t in ipairs(trees) do
    local shift=0
    for j,q in ipairs(trees) do
      if i~=j and abs(q.cy-t.cy)<q.ry+t.ry and field.clear(t.x,t.cy,q.x,q.cy,4) then
        local near=max(0,1-abs(q.cx-t.cx)/(1.37*(q.rx+t.rx)))
        shift=shift+(q.cx>t.cx and -1 or 1)*near*min(1,q.h/t.h)*.46*t.rx
      end
    end
    shifts[i]=shift
  end
  for i,t in ipairs(trees) do
    if field.free(t.cx+shifts[i],t.cy)>12 then t.cx=t.cx+shifts[i] end
  end
  for i,t in ipairs(trees) do
    local G=t.G
    local phase=G(0,6.28)
    local function offer(x,y,shade,outer)
      if x<5 or x>o.width-5 or y<5 or field.free(x,y)<max(11,t.h*.032) then return end
      local own=distance(t,x,y)
      for j,q in ipairs(trees) do
        if i~=j then
          local rival=distance(q,x,y)
          if rival<1.14 and rival<own+.09 and field.clear(q.cx,q.cy,x,y,4) then
            t.lost=t.lost+1;return
          end
        end
      end
      t.targets[#t.targets+1]={x,y,shade,outer}
    end
    -- Distinct masses of foliage separated by glimpses of sky.
    for k=1,19 do
      local a=k*2.399963+phase
      local radius=((k-.5)/19)^.39*(.92+.125*sin(3*a+phase)+.069*cos(5*a))
      local x=t.cx+t.rx*radius*cos(a)
      local y=t.cy+t.ry*radius*sin(a)
      if t.name=="oak" then y=y-.11*t.ry*cos(2*a+phase) end
      if t.name=="cherry" then y=y-.29*t.ry*abs(cos(a)) end
      local tone=G(-.16,.13)+.42-.31*radius*sin(a)+.12*radius*cos(a)
      for n=1,7 do
        local u,v=G(0,6.283),G(.025,.217)
        offer(x+t.rx*v*cos(u),y+t.ry*v*sin(u),tone+G(-.095,.095))
      end
    end
    -- Probe open pockets above or beside the main mass. No assumptions
    -- about line length, text columns or the location of the page edge.
    if o.roam~=false and t.name~="spruce" and t.h>210 then
      for dir=-1,1,2 do
        local best,score
        for u=.42,.90,.06 do
          local y=t.y-u*t.h
          for d=1.03*t.rx,min(.53*t.h,t.rx*1.45),10 do
            local x=t.cx+d*dir
            local space=min(field.free(x,y),x,o.width-x)
            local s=d+1.35*min(.12*t.h,space)
            if space>max(20,t.h*.058) and (not best or s>score) then best,score={x,y},s end
          end
        end
        if best then
          for n=1,14 do
            local f=.58+.42*n/14
            offer(t.cx+(best[1]-t.cx)*f+G(-.066,.066)*t.h,
              t.cy+(best[2]-t.cy)*f+G(-.063,.063)*t.h,G(.3,.75),true)
          end
        end
      end
    end
  end
  return trees,links
end

-- Bisect along the wider axis of each set of buds. Recursion terminates
-- in small sprays. Cross-sectional area follows downstream leaf demand.
function M.fork(points,G,emit,tip,root,radius)
  local function grow(t,start,r,depth)
    local x,y,lo,hi,top,base=0,0,1e6,0,1e6,0
    for _,p in ipairs(t) do
      x,y=x+p[1],y+p[2]
      lo,hi,top,base=min(lo,p[1]),max(hi,p[1]),min(top,p[2]),max(base,p[2])
    end
    x,y=x/#t,y/#t
    local last=#t<=3 or depth>7
    local f=last and 1 or G(.32,.58)
    local finish={start[1]+(x-start[1])*f,start[2]+(y-start[2])*f}
    local rad=r*(last and .21 or .91)
    if not emit(start,finish,r,rad,depth) then return end
    if last then
      for _,p in ipairs(t) do
        if emit(finish,p,rad,.09,depth+1) then tip(p) end
      end
      return
    end
    local dim=(hi-lo)*G(.75,1.45)>base-top and 1 or 2
    table.sort(t,function(a,b)
      return a[dim]<b[dim] or (a[dim]==b[dim] and a[3-dim]<b[3-dim])
    end)
    local n=math.floor(#t*G(.35,.68))
    local l,rgt={},{}
    for i,p in ipairs(t) do if i<=n then l[#l+1]=p else rgt[#rgt+1]=p end end
    grow(l,finish,rad*sqrt(#l/#t),depth+1)
    grow(rgt,finish,rad*sqrt(#rgt/#t),depth+1)
  end
  if #points>0 then grow(points,root,radius,0) end
end
return M
