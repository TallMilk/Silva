-- Silva | a small scanline watercolor renderer for LuaTeX and texlua.
-- Artwork is specified in thousandths of page height. No external assets.
local M={}
local min,max,abs,sqrt,floor,ceil,cos,sin,exp=math.min,math.max,math.abs,math.sqrt,math.floor,math.ceil,math.cos,math.sin,math.exp
local function clamp(x) return max(0,min(1,x)) end
local function smooth(t) t=clamp(t); return t*t*(3-2*t) end
local function mix(a,b,t)
  return {a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t,a[3]+(b[3]-a[3])*t}
end
local function random(seed)
  local st=seed%2147483646+1
  return function(a,b)
    st=(st*48271)%2147483647
    local v=st/2147483647
    if not a then return v end
    return a+(b-a)*v
  end
end
local palettes={
  glade="10252b 163e39 286042 548336 97ae3b d9d963 fff1a1 82baa3 25535b 332c29 855837 dcab5d",
  honey="221c28 333224 57532a 81942d b9b71f f4cb28 ffe8a3 b5b773 677751 35202a 974524 f49835",
  rain="101a31 103247 12565a 258378 67a573 b3ce7d fde7ac 7ab5ba 315979 1b2135 625056 d09a63"
}
M.palettes=palettes
local function palette(name)
  local p={}
  for c in assert(palettes[name],"unknown Silva palette"):gmatch("%x+") do
    p[#p+1]={tonumber(c:sub(1,2),16),tonumber(c:sub(3,4),16),tonumber(c:sub(5,6),16)}
  end
  return table.unpack(p)
end
local white={255,255,255}
-- Adaptive median cut over the painted pixels. Reserve index zero for paper.
-- A 5-bit histogram bounds the sorting work independently of print resolution.
local function indexed(rows,hist)
  local points={}
  for _,p in pairs(hist) do
    points[#points+1]=p
    for i=1,3 do p[i]=p[i]/p[4] end
  end
  local function box(t)
    local lo,hi,count={255,255,255},{0,0,0},0
    for _,p in ipairs(t) do
      count=count+p[4]
      for i=1,3 do lo[i]=min(lo[i],p[i]);hi[i]=max(hi[i],p[i]) end
    end
    local dim,span=1,0
    for i=1,3 do
      if hi[i]-lo[i]>span then dim,span=i,hi[i]-lo[i] end
    end
    return {t=t,dim=dim,score=span*count^.32,count=count}
  end
  local boxes={box(points)}
  while #boxes<255 do
    local i=1
    for j=2,#boxes do if boxes[j].score>boxes[i].score then i=j end end
    local b=boxes[i]
    if b.score<=0 then break end
    local dim=b.dim
    table.sort(b.t,function(u,v)
      if u[dim]==v[dim] then return u[5]<v[5] end
      return u[dim]<v[dim]
    end)
    local l,r,n={},{},0
    for j,p in ipairs(b.t) do
      if n<b.count*.5 and j<#b.t then l[#l+1]=p else r[#r+1]=p end
      n=n+p[4]
    end
    boxes[i]=box(l); boxes[#boxes+1]=box(r)
  end
  local colors={string.char(255,255,255)}
  local lut={[32768]=string.char(0)}
  for i,b in ipairs(boxes) do
    if b.count>0 then
      local v={0,0,0}
      for _,p in ipairs(b.t) do
        lut[p[5]]=string.char(i)
        for j=1,3 do v[j]=v[j]+p[j]*p[4] end
      end
      for j=1,3 do v[j]=floor(v[j]/b.count+.5) end
      colors[#colors+1]=string.char(table.unpack(v))
    end
  end
  for j,t in ipairs(rows) do
    for k=1,#t do t[k]=lut[t[k]] end
    rows[j]=string.char(0)..table.concat(t)
  end
  return table.concat(colors)
end
local function png(w,h,rows,hist)
  local colors=indexed(rows,hist)
  local function int(n) return string.pack(">I4",n) end
  local function chunk(k,data)
    local s=k..data
    return int(#data)..s..int(zlib.crc32(0,s))
  end
  return "\137PNG\13\10\26\10"..chunk("IHDR",int(w)..int(h).."\8\3\0\0\0")..chunk("PLTE",colors)
    ..chunk("IDAT",zlib.compress(table.concat(rows),6))..chunk("IEND","")
end

-- Value noise in continuous paper coordinates. Different octaves drive
-- water blooms, dry-brush breakup and the edge that faces the type.
local function noise(r,step,width)
  local cells={}
  for j=1,(ceil(1010/step)+4)*(ceil(width/step)+4) do cells[j]=r(-1,1) end
  local stride=ceil(width/step)+4
  return function(x,y)
    x,y=x/step,y/step
    local u,v=floor(x),floor(y)
    local f,g=x-u,y-v
    f,g=f*f*(3-2*f),g*g*(3-2*g)
    local k=1+v*stride+u
    local a,b=cells[k],cells[k+stride]
    return (a+(cells[k+1]-a)*f)*(1-g)+(b+(cells[k+stride+1]-b)*f)*g
  end
end

function M.render(o)
  local R=random(o.seed)
  local function gauss() return (R()+R()+R()+R()-2)*1.64 end
  local function chance(p) return R()<p end
  local ink,pine,jade,moss,leaf,lime,sun,mist,blue,bark,rust,gold=palette(o.palette)
  local h=o.height
  local s=h/1000
  local w=ceil(o.width*s)
  local red,green,blueChannel={},{},{}
  for i=1,w*h do red[i],green[i],blueChannel[i]=255,255,255 end
  local forest=o.forest and o.forest.profile and o.forest
  local scales,reaches={},{}
  local mapping=forest
  if forest then
    for j=0,h-1 do scales[j],reaches[j]=forest.profile((j+.5)/s) end
  end
  -- Intersect a brush outline with horizontal scanlines, in pairs.
  local function poly(v,col,alpha)
    local rows,lo,hi={},h,-1
    local x,y=v[#v-1]*s,v[#v]*s
    for j=1,#v,2 do
      local a,b=v[j]*s,v[j+1]*s
      local first,last=max(0,ceil(min(y,b)-.5)),min(h-1,ceil(max(y,b)-.5)-1)
      if first<=last then
        local m=(a-x)/(b-y)
        lo,hi=min(lo,first),max(hi,last)
        for i=first,last do
          local t=rows[i] or {}
          t[#t+1]=ceil(x+(i+.5-y)*m-.5)
          rows[i]=t
        end
      end
      x,y=a,b
    end
    local r,g,b,f=col[1]*alpha,col[2]*alpha,col[3]*alpha,1-alpha
    for y0=lo,hi do
      local row=rows[y0]
      if row then
        table.sort(row)
        for j=1,#row-1,2 do
          local left,right=row[j],row[j+1]
          if mapping then
            left,right=floor(.5+left*scales[y0]),floor(.5+right*scales[y0])
            if forest.right then left,right=w-right,w-left end
          end
          for k=y0*w+1+max(0,left),y0*w+min(w,right) do
            red[k],green[k],blueChannel[k]=red[k]*f+r,green[k]*f+g,blueChannel[k]*f+b
          end
        end
      end
    end
  end
  local function add(v,x,y) v[#v+1]=x; v[#v+1]=y end
  -- A loaded round brush. Split edges at random midpoints, recursively.
  local function dab(x,y,rx,ry,a,c,opacity,rough)
    if x+rx+ry<0 or y+rx+ry<0 or x-rx-ry>o.width or y-rx-ry>1000 then return end
    local sn,cs=sin(a),cos(a)
    local v={}
    local function edge(x1,y1,x2,y2,d)
      if d>0 then
        local k=R(-rough,rough)
        local u,b=(x1+x2)*.5+(y1-y2)*k,(y1+y2)*.5+(x2-x1)*k
        edge(x1,y1,u,b,d-1);edge(u,b,x2,y2,d-1)
      else add(v,x+cs*rx*x1-sn*ry*y1,y+sn*rx*x1+cs*ry*y1) end
    end
    local n=rx>8 and 10 or 7
    local d=rx>19 and 4 or rx>7 and 2 or 0
    local x1,y1=1,0
    for i=1,n do
      local k=i*6.283185/n
      local rr=R(1-rough,1+rough)
      local x2,y2=cos(k)*rr,sin(k)*rr
      edge(x1,y1,x2,y2,d)
      x1,y1=x2,y2
    end
    poly(v,c,opacity)
  end
  local function mark(x,y,a,len,c,op)
    local dx,dy=len*cos(a),len*sin(a)
    local q=R(.16,.52)
    poly({x,y,x+.23*dx-q*dy,y+.23*dy+q*dx,x+.65*dx-q*dy,y+.65*dy+q*dx,
      x+dx,y+dy,x+.76*dx+.65*q*dy,y+.76*dy-.65*q*dx,x+.3*dx+.7*q*dy,y+.3*dy-.7*q*dx},c,op)
  end
  -- Tapered, irregular paths with a round join at each bend.
  local function stroke(p,c,alpha)
    local v,back={},{}
    for i=1,#p do
      local a,b=p[max(i-1,1)],p[min(i+1,#p)]
      local dx,dy=b[1]-a[1],b[2]-a[2]
      local x,y,r=table.unpack(p[i])
      local t=r/max(.01,sqrt(dx*dx+dy*dy))
      add(v,x-t*dy,y+t*dx); add(back,x+t*dy,y-t*dx)
    end
    for i=#back-1,1,-2 do add(v,back[i],back[i+1]) end
    poly(v,c,alpha)
  end
  local function path(points,rough)
    local p={points[1]}
    local function split(a,b)
      local dx,dy=b[1]-a[1],b[2]-a[2]
      if dx*dx+dy*dy>36 then
        local k=R(-rough,rough)
        local m={(a[1]+b[1])*.5-dy*k,(a[2]+b[2])*.5+dx*k,(a[3]+b[3])*R(.44,.56)}
        split(a,m); split(m,b)
      else p[#p+1]=b end
    end
    for j=2,#points do split(points[j-1],points[j]) end
    return p
  end
  local function branch(points,c,alpha,rough,wood)
    local p=path(points,rough)
    stroke(p,c,alpha)
    if wood then
      -- Broken vertical streaks and exposed warm wood along the lit edge.
      for j=1,ceil(#p*.75) do
        local i=floor(R(1,#p))
        local t=R(-.96,1.05)
        local v={}
        local last=min(#p,i+floor(R(3,27)))
        local width=R(.025,.21)
        for m=i,last do
          local z=p[m]
          v[#v+1]={z[1]+z[3]*(t+R(-.045,.045)),z[2],z[3]*width*sin(math.pi*(m-i)/(last-i))}
        end
        stroke(v,t>.62 and (chance(.4) and gold or rust) or (chance(.5) and ink or blue),R(.14,.69))
      end
    end
    return p
  end
  local function cloud(x,y,rad,c,opacity)
    for i=1,4 do
      dab(x+gauss()*rad*.19,y+gauss()*rad*.2,rad*R(.52,1.12),rad*R(.35,.87),R(-1,1),c,opacity*R(.22,.5),.36)
    end
  end
  local function foliage(x,y,z,c1,c2,density)
    local base=mix(c1,c2,R())
    cloud(x,y,18*z,base,.55)
    for i=1,density do
      local a=R(-3.14,3.14)
      local px,py=x+gauss()*13*z,y+gauss()*9*z
      local c=mix(c1,c2,R())
      if chance(.64) then dab(px,py,R(4,14)*z,R(2,8)*z,a,c,R(.15,.63),.39) end
      for j=1,5 do
        local k=R(2,9)*z
        mark(px+gauss()*4*z,py+gauss()*4*z,a+R(-1.7,1.7),k,c,R(.29,.9))
      end
    end
  end
  local function twig(x,y,a,len,rad,n,c,c1,c2)
    local pts={{x,y,rad}}
    for i=1,5 do
      a=a+R(-.4,.4)
      x,y=x+len*.2*cos(a),y+len*.2*sin(a)
      pts[i+1]={x,y,rad*(1-i*.15)}
    end
    branch(pts,c,.93,.065)
    if n>0 then
      local side=chance(.5) and 1 or -1
      for j=1,2 do
        local p=pts[j==1 and 6 or floor(R(3,6))]
        twig(p[1],p[2],a+side*(j==1 and R(-.23,.28) or R(.48,1.1)),len*R(.51,.78),rad*.61,n-1,c,c1,c2)
      end
    elseif c1 and chance(.74) then
      foliage(x,y,R(.39,1.08),c1,c2,6)
    end
  end

  -- The far wood dissolves into a yellow clearing behind the main fork.
  local adaptive=o.space~=nil
  local primary=adaptive and o.sites[1]
  local woodland=forest or not adaptive or (not o.forest and primary.x<152 and primary.r>82 and primary.h>775 and o.woodland~=false)
  local light=R(139,169)
  if woodland then
  for i=1,85 do
    local x,y=R(-32,188),R(0,940)
    cloud(x,y,R(40,118),mix(mist,y<480 and sun or blue,R()),R(.15,.52))
  end
  for i=1,38 do
    local x,y=R(-15,230),R(183,914)
    local dx,r=R(-58,56),R(1.5,10)
    local c=mix(blue,moss,R())
    local p=branch({{x,y+110,r*1.45},{x+R(-10,10),y-90,r},{x+dx*.5,y-262,r*.81},{x+dx,y-480,.6}},c,R(.09,.28),.019)
    for j=1,3 do
      local q=p[floor(R(10,#p))]
      branch({q,{q[1]+R(-24,24),q[2]-61,1},{q[1]+R(-70,70),q[2]-110,0}},c,.17,.07)
    end
  end
  for i=1,55 do
    local x,y=R(-30,196),R(10,860)
    cloud(x,y,R(12,61),mix(mist,y>506 and jade or lime,R()),R(.16,.57))
  end
  for j=1,8 do
    local x=R(-22,180)
    local dx=R(-83,64)
    local c=mix(blue,rust,R(0,.6))
    local p=branch({{x,920,R(4,13)},{x+R(-12,12),655,5},{x+dx*.5,436,4},{x+dx,80,1}},c,R(.18,.5),.021)
    for i=1,4 do
      local q=p[floor(R(28,#p))]
      twig(q[1],q[2],R(-2.6,-.55),R(36,91),1.1,2,mix(c,white,.34))
    end
  end
  for i=1,90 do
    local x,y=R(-20,192),R(365,930)
    if x<103 or y>658 or chance(.24) then
      foliage(x,y,R(.55,1.84),mix(mist,blue,.3),chance(.5) and leaf or jade,7)
    end
  end
  for i=1,18 do
    cloud(light+gauss()*25,R(229,372),R(16,86),mix(sun,white,R(.14,.89)),.34)
  end
  for i=1,74 do
    local x,y=R(-40,375),R(-34,326)
    if x<102 or y<123 or (x<180 and y<202) then
      cloud(x,y,R(25,88),mix(moss,lime,R()),R(.32,.89))
    end
  end
  for i=1,121 do
    local x=R(-30,365)
    local y=R(-26,54)+R(0,199)*exp(-x/111)
    foliage(x,y,R(.8,2.38),chance(.45) and pine or moss,chance(.53) and leaf or lime,13)
  end
  -- Secondary standards at the paper edge.
  for j=1,3 do
    local x=R(-55,35)
    local p=branch({{x,942,24},{x+18,705,11},{x+R(-7,23),430,10},{x+R(-52,72),-45,7}},mix(pine,bark,R()),.83,.034,true)
    for i=1,6 do
      local q=p[floor(R(17,#p))]
      twig(q[1],q[2],R(-2.25,-.5),R(34,99),R(1.1,4.4),3,pine,jade,moss)
    end
  end
  if not adaptive or forest then
  -- Root flare, bent leader and arching limbs. Independent scaffold per seed.
  local root,knee,elbow,fork=R(34,68),R(28,87),R(23,74),R(55,98)
  local main=branch({{root-6,945,53},{root,902,33},{root-5,843,23},{knee,634,18},{elbow,471,15},{fork,303,13},
    {fork+R(-35,12),190,11},{R(36,112),64,8},{R(55,174),-42,3}},mix(ink,bark,.46),.98,.037,true)
  if forest then forest.leader=main end
  for j=1,6 do
    local x=root+R(-40,60)
    branch({{root,852,12},{x,918,R(5,12)},{x+R(-90,90),R(920,959),.3}},bark,.83,.07,true)
  end
  local shoulder=R(113,148)
  local crown=branch({{fork-5,326,11},{shoulder-23,247,8},{shoulder,174,6},{shoulder+43,111,5},
    {R(206,252),70,3.6},{312,48,2},{R(385,470),R(4,61),.2}},ink,.97,.061,true)
  local secondary=branch({{elbow,475,12},{elbow-11,403,8},{-4,315,5},{-81,132,.6}},ink,.94,.058)
  for _,p in ipairs({main,crown,secondary}) do
    for j=1,16 do
      local q=p[floor(R(1,#p))]
      if q[2]<421 and (q[1]<90 or chance(.7)) then
        local angle=R(-2.91,-.06)
        if q[1]>115 then angle=R(-1.65,.83) end
        twig(q[1],q[2],angle,R(28,86),R(1.2,3.8),3,ink,chance(.55) and pine or jade,chance(.36) and leaf or moss)
      end
    end
  end
  for i=1,9 do
    local q=crown[floor(R(#crown*.42,#crown))]
    twig(q[1],q[2],R(-.45,.94),R(22,59),1.45,3,pine,moss,chance(.54) and lime or leaf)
  end
  -- Umbrellas of shadow with a few sharply sunlit sprigs.
  for i=1,43 do
    local x=R(-20,372)
    local y=R(-10,65)+R(0,115)*exp(-x/138)
    foliage(x,y,R(.71,1.88),ink,chance(.37) and moss or jade,13)
  end
  for i=1,11 do
    local q=main[floor(R(#main*.48,#main))]
    foliage(q[1]+gauss()*36,q[2],R(.7,1.54),jade,chance(.44) and lime or pine,10)
  end
  end
  -- A bank beneath the roots, receding bands of earth and grasses.
  for i=1,132 do
    local x,y=R(-60,270),R(871,1028)
    dab(x,y,R(25,126),R(7,44),R(-.17,.28),mix(jade,chance(.5) and gold or blue,R()),R(.18,.69),.38)
  end
  for i=1,123 do
    local x,y=R(-40,240),R(757,996)
    if x<105 or y>847 then
      foliage(x,y,R(.68,2.15),y<835 and jade or ink,chance(.3) and leaf or pine,10)
    end
  end
  local function fern(x,y,a,length,c)
    local p={{x,y,length*.012}}
    local curve=R(-.11,.11)
    for i=1,14 do
      a=a+curve
      x,y=x+length/14*cos(a),y+length/14*sin(a)
      p[#p+1]={x,y,length*.012*(1-i/15)}
      if i>2 then
        for side=-1,1,2 do
          mark(x,y,a+side*R(.67,1.25),length*R(.11,.18)*sin(math.pi*(i-1)/14)^.61,c,.91)
        end
      end
    end
    stroke(p,c,.93)
  end
  for i=1,51 do
    local x=R(-15,265)
    local y=R(836,993)+max(0,x-103)*.52
    for j=1,4 do
      fern(x,y,R(-3.02,-.18),R(21,79),chance(.73) and mix(ink,jade,R()) or mix(moss,lime,R()))
    end
  end
  for i=1,54 do
    local x=R(10,311)
    dab(x,966+gauss()*17,R(3,49),R(1,5),R(-.23,.19),mix(bark,gold,R()),R(.2,.65),.38)
  end
  for i=1,317 do
    local y=R(0,991)
    local x=R(-10,165)+(y<103 and R(30,264) or 0)
    local r=R(.28,1.82)
    dab(x,y,r,r,R(0,6),chance(.76) and white or sun,R(.46,.98),.24)
  end
  if not adaptive or forest then
  -- Fine outriders follow the rim of the canopy.
  for i=1,5 do
    local x=R(184,341)
    twig(x,91-.165*(x-179),R(-.64,.26),R(32,63),1.03,2,pine,jade,leaf)
  end
  for i=1,76 do
    local x=R(140,470)
    local y=99-.19*(x-165)+gauss()*13
    local r=R(.66,2.86)
    dab(x,y,r,r*.83,0,chance(.4) and moss or jade,R(.3,.9),.24)
  end
  end
  end
  local stats,wet
  local field=adaptive and o.space.free or function() return 1000 end
  if adaptive then
    -- Fade only the distant forest. The independent leaders and tips drawn
    -- afterwards can extend far beyond that silhouette.
    mapping=nil
    if forest then
      -- Lift pigment from the distant layers before growing the new forks.
      local rand=random(o.seed+241)
      local a,b,c=noise(rand,36,o.width),noise(rand,12,o.width),noise(rand,3,o.width)
      for j=0,h-1 do
        local y=(j+.5)/s
        local extent=scales[j]*(183+9*sin(y*.032)+9*cos(y*.017)
          +248*exp(-(y/81)^2)+177*exp(-((1000-y)/89)^2))
        for i=0,w-1 do
          local k=j*w+i+1
          if green[k]<255 then
            -- The rounded-up final pixel may straddle the right page edge.
            local x=max(0,forest.x((i+.5)/s))
            local q=min(extent,reaches[j]-9)-x+(21*a(x,y)+17*b(x,y)+9*c(x,y))*min(1,scales[j]^.54)
            local dark=clamp((179-green[k])/117)
            local f=.34*smooth((q+5)/40)+.66*smooth((q+dark*27-5)/10)
            red[k],green[k],blueChannel[k]=255+(red[k]-255)*f,255+(green[k]-255)*f,255+(blueChannel[k]-255)*f
          end
        end
      end
    elseif woodland then
      local rand=random(o.seed+241)
      local a,b,c=noise(rand,36,o.width),noise(rand,12,o.width),noise(rand,3,o.width)
      for j=0,h-1 do
        local y=(j+.5)/s
        local reach=min(167,primary.r*1.72)+7*sin(y*.028)+208*exp(-(y/93)^2)+157*exp(-((1000-y)/76)^2)
        for i=0,min(w-1,ceil(590*s)) do
          local x=(i+.5)/s
          local k=j*w+i+1
          local edge=reach-x+26*a(x,y)+15*b(x,y)+7*c(x,y)
          local room=field(x,y)
          local f=smooth((edge+8)/42)*smooth((room-7+13*a(x,y)+9*b(x,y)+6*c(x,y))/44)
          red[k],green[k],blueChannel[k]=255+(red[k]-255)*f,255+(green[k]-255)*f,255+(blueChannel[k]-255)*f
        end
      end
    end
    o.woodland=woodland and true or false
    local brush={twig=twig,foliage=foliage,colors={ink,pine,jade,moss,leaf,lime,sun,mist,blue,bark,rust,gold},
      random=random,stream=function(n) R=random(n) end,dab=dab,mark=mark,branch=branch,
      stroke=stroke,cloud=cloud,mix=mix}
    if o.forest then require("silva-forest").floor(o,brush,false) end
    local stand
    if forest then stand=require("silva-forest").extend(forest,o,brush) end
    stats=require("silva-grove").grow(o,brush)
    if o.forest then require("silva-forest").floor(o,brush,true) end
    if stand then stats[#stats+1]=stand end
    if (o.water or .68)>0 then
      wet=require("silva-water").solve(w,h,s,{red,green,blueChannel},field,random(o.seed+15),o.water or .68)
    end
  end
  -- Resample wet edges on a distorted grid. Pool pigment on the
  -- dark side of each wash and leave the untouched paper exactly white.
  local grain=random(o.seed+3242)
  local nw=max(800,o.width+5)
  local swell,bloom,tooth,fibre=noise(grain,39,nw),noise(grain,11,nw),noise(grain,3.6,nw),noise(grain,1.32,nw)
  -- Skip untouched paper tiles, with a halo for resampling and capillarity.
  local active={}
  local stride=ceil(w/32)
  if adaptive then
    for j=0,h-1 do
      for i=0,stride-1 do
        local tile=1+i+floor(j/32)*stride
        if not active[tile] then
          for k=1+j*w+i*32,j*w+min(w,(i+1)*32) do
            if green[k]<254.98 then active[tile]=true;break end
          end
        end
      end
    end
    local visible={}
    for tile in pairs(active) do
      for u=-1,1 do for v=-1,1 do visible[tile+u+v*stride]=true end end
    end
    active=visible
  end
  local rows,hist={},{}
  local function byte(x) return min(255,max(0,floor(x+.5))) end
  for j=0,h-1 do
    local y=(j+.5)/s
    local limit=adaptive and o.width or o.limit and o.limit(y) or o.width
    local row={}
    local rayY=max(6,y-229)
    for i=0,w-1 do
      local x=(i+.5)/s
      local k=o.flip and w-i or i+1
      local room=field(x,y)
      if x>=limit or room<=4 or (adaptive and not active[1+floor(i/32)+floor(j/32)*stride]) then row[k]=32768
      else
        local a,b,d,f=swell(x,y),bloom(x,y),tooth(x,y),fibre(x,y)
        local fade
        local vx=min(w-1,max(0,i+floor(.5+s*(1.34*b+.85*d+.53*f+grain(-.29,.29)))))
        local vy=min(h-1,max(0,j+floor(.5+s*(1.3*a-.74*d+.39*f+grain(-.29,.29)))))
        local ix=1+vy*w+vx
        local r,g,c=red[ix],green[ix],blueChannel[ix]
        if wet then r,g,c=wet((vx+.5)/s,(vy+.5)/s,r,g,c) end
        if adaptive then
          fade=smooth((room-9+7*a+8*b+5*d+3*f)/24)
        else
        local edge=limit-x+20*a+16*b+7*d+3*f
        fade=smooth((limit-x)/14)
        local reach=180+9*sin(y*.032)+9*cos(y*.017)+248*exp(-(y/81)^2)+177*exp(-((1000-y)/89)^2)
        local contour=min(edge-14,reach-x+22*a+17*b+8*d+5*f)
        local silhouette=clamp((179-g)/117)
        local wash=smooth((contour+5)/44)
        local broken=smooth((contour+silhouette*33-6+grain(-3,3))/9)
        fade=fade*(wash*.34+broken*.66)
        if y<170 or y>852 then
          local cap=min(y,1000-y)
          local target=111-0.205*(x-155)+22*a+12*b+7*d+5*f
          local band=smooth((target-cap+silhouette*23)/17)
          local overhang=smooth((x-138)/82)*smooth((max(170-y,y-852))/45)
          fade=fade*(1-overhang*(1-band))
        end
        end
        local contrast=(green[max(1,ix-1)]+green[min(w*h,ix+1)]+green[max(1,ix-w)]+green[min(w*h,ix+w)])*.25-g
        local pigment=1+.093*a+.088*b+.077*d+.077*f+grain(-.05,.05)
        local granule=grain(-5,5)+d*5+f*6-max(0,contrast)*.41
        local lum=adaptive and smooth((g-45)/63) or clamp((g-28)/54)
        local glow=0
        local sunX=forest and forest.x(x)/scales[j] or x
        if woodland and y>210 and y<844 and sunX<259 then
          local t=(light-sunX)/rayY
          local ray=.77*exp(-((t-.3)*27)^2)+.52*exp(-((t-.145)*43)^2)+.47*exp(-((t-.49)*12)^2)+.35*exp(-((t+.04)*13)^2)+.31*exp(-((t-.22)*98)^2)
          glow=(ray*(1+a*.3)*smooth((y-232)/59)*smooth((827-y)/369)+.39*exp(-((sunX-light)/56)^2-((y-316)/106)^2))*lum
        end
        if adaptive and r>=254.8 and g>=254.8 and c>=254.8 then fade=0 end
        local t=fade*(o.strength or 1)
        local function tone(v,l)
          return byte(255+t*((v-255)*pigment*(1-glow)+glow*(l-255)+granule*min(1,(255-g)/27)))
        end
        r,g,c=tone(r,255),tone(g,252),tone(c,193)
        if r==255 and g==255 and c==255 then row[k]=32768
        else
          local bin=(r>>3)*1024+(g>>3)*32+(c>>3)
          local p=hist[bin]
          if p then p[1],p[2],p[3],p[4]=p[1]+r,p[2]+g,p[3]+c,p[4]+1
          else hist[bin]={r,g,c,1,bin} end
          row[k]=bin
        end
      end
    end
    rows[j+1]=row
  end
  return png(w,h,rows,hist),stats
end
return M
