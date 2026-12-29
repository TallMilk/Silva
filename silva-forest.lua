-- Plan contiguous woodland from the paper inward. All lengths are measured
-- in thousandths of page height, independent of the output resolution.
local M={}
local min,max,abs,exp,sin,cos,floor,ceil=math.min,math.max,math.abs,math.exp,math.sin,math.cos,math.floor,math.ceil
local function envelope(v,slope,radius)
  -- Largest slope-limited minorant. A narrow obstruction influences both
  -- approaches; a line break is too short to turn into a new clearing.
  local a,b={},{}
  for i=1,250 do a[i]=min(v[i],(a[i-1] or 2000)+4*slope) end
  for i=249,1,-1 do a[i]=min(a[i],a[i+1]+4*slope) end
  for i=1,250 do
    local sum=0
    for k=-radius,radius do sum=sum+a[max(1,min(250,i+k))]*(radius+1-abs(k)) end
    b[i]=sum/(radius+1)^2
  end
  return function(y)
    local t=max(1,min(249.999,y/4+.5))
    local j=floor(t)
    return b[j]+(b[j+1]-b[j])*(t-j)
  end
end

local function margin(width,space,right)
  local function pos(u) return right and width-u or u end
  local runs={}
  for i=1,250 do
    local d=2
    while d<min(590,width) and space.free(pos(d),4*i-2)>4 do d=d+4 end
    runs[i]=d-2
  end
  local trunk=envelope(runs,.29,9)
  local edge=envelope(runs,1.65,4)
  local sorted={table.unpack(runs)}
  table.sort(sorted)
  local typical=min(305,sorted[80])
  local score,span,longest=0,0,0
  for i=1,250 do
    local u=trunk(i*4-2)
    span=u>=44 and span+4 or 0
    longest=max(longest,span)
    score=score+min(270,u)+.24*min(440,edge(i*4-2))
  end
  if longest<580 or typical<48 or sorted[1]<18 then return end
  local function profile(y)
    local cap=min(y,1000-y)
    local core=min(typical*1.23,300,trunk(y))
    local scale=max(.19,core/207)
    if typical<168 then
      -- Even a slim binding can open into a broad arch above the title.
      scale=scale+(1-typical/168)*.54*exp(-(cap/91)^2)
    end
    -- The arch and root bank can fan out faster than the woody axis.
    local reach=min(edge(y),core+min(145,core*.62)+235*exp(-(cap/98)^2))
    return scale,reach
  end
  return {x=pos,right=right,trunk=trunk,edge=edge,profile=profile,
    typical=typical,score=score*longest^.42}
end

function M.plan(width,space,count,side,species,layout)
  local sites=space.sites(count,side)
  if layout=="adaptive" or (layout~="forest" and species~="mixed") then return sites end
  local a=margin(width,space,false)
  local b=margin(width,space,true)
  -- LuaTeX has already mirrored the obstacle map for an explicit right side.
  local f=a
  if b and (not a or (side~="left" and side~="right" and b.score>a.score)) then f=b end
  if not f then return sites,{pockets=true} end
  local openings={}
  for y=126,866,12 do
    local u=f.edge(y)
    local depth=u-f.typical
    if depth>68 and f.trunk(y)>40 and (y>179 or space.free(f.x(u-42),y)>48) then
      local x=min(u-33,f.typical+252)
      local room=min(96,space.free(f.x(x),y))
      openings[#openings+1]={x=x,y=y,score=min(depth,260)+room-.0008*(y-490)^2}
    end
  end
  table.sort(openings,function(p,q) return p.score>q.score or p.score==q.score and p.y<q.y end)
  f.bays={}
  for _,p in ipairs(openings) do
    local accept=true
    for _,q in ipairs(f.bays) do if abs(q.y-p.y)<198 then accept=false end end
    if accept and #f.bays<3 then f.bays[#f.bays+1]=p end
  end
  -- Where a full-width clearing opens below the last line, grow a second
  -- storey from the bank. Never squeeze separate trees into the main trunk.
  local companions={}
  for _,p in ipairs(sites) do
    if f.x(p.x)>f.typical+74 and p.base>902 and p.h>=135 and p.h<645
      and space.clear(f.x(f.typical*.57),p.base-.064*p.h,p.x,p.base-.064*p.h,15) then
      companions[#companions+1]=p
    end
  end
  if #companions>0 then
    for i=#f.bays,1,-1 do
      if f.bays[i].y>700 then table.remove(f.bays,i) end
    end
  end
  return companions,f
end

-- Anchor lateral crowns to an actual sample on the original leader. Split
-- the available light into forks with the same solver used for whole trees.
function M.extend(f,o,b)
  local R=b.random(o.seed+8041)
  local ink,pine,jade,moss,leaf,lime,sun,mist,blue,bark=table.unpack(b.colors)
  local stat={species="forest",x=f.x(f.typical*.25),y=920,arcs=0,shaded=0,detours=0,reach=0}
  for _,p in ipairs(f.bays) do
    local start
    for _,q in ipairs(f.leader) do
      if not start or abs(q[2]-p.y-87)<abs(start[2]-p.y-87) then start=q end
    end
    local root={f.x(start[1]*f.profile(start[2])),start[2]}
    local targets={}
    -- Distant crowns in the same opening, set behind the sunlit sprays.
    for i=1,23 do
      local t=R(.04,.8)
      local u=f.x(f.typical*.65+t*(p.x-f.typical*.65))
      local v=p.y+R(-39,84)
      if o.space.free(u,v)>28 and o.space.clear(root[1],root[2],u,v,8) then
        b.cloud(u,v,R(16,40),b.mix(mist,blue,R(.03,.53)),.34)
      end
    end
    for j=1,16 do
      local t=R(.25,1)
      local x=p.x-(1-t)*(p.x-f.typical*.69)
      local y=p.y+R(-41,41)+27*sin(6*t)+17
      for i=1,6 do
        local u,v=f.x(x+R(-25,25)),y+R(-16,16)
        if o.space.free(u,v)>19 then targets[#targets+1]={u,v,t} else stat.shaded=stat.shaded+1 end
      end
    end
    -- Pull the first fork back toward the shoulder. A few closer buds
    -- send secondary limbs into the light above and below the main arc.
    local G=b.random(o.seed+floor(p.y)*127)
    for i=1,3 do
      local X=root[1]+(f.x(p.x)-root[1])*G(.26,.63)
      local Y=p.y+G(-42,59)
      for j=1,4 do
        local u,v=X+G(-21,21),Y+G(-12,12)
        if o.space.free(u,v)>27 then targets[#targets+1]={u,v,.15} end
      end
    end
    local function emit(a,c,r,s,depth)
      local path={a,c}
      if o.space.clear(a[1],a[2],c[1],c[2],r+6) then
        if depth<3 then
          local dx,dy=c[1]-a[1],c[2]-a[2]
          local m={a[1]+dx*.42,a[2]+dy*.42-abs(dx)*G(.07,.26)}
          if o.space.clear(a[1],a[2],m[1],m[2],r+6)
            and o.space.clear(m[1],m[2],c[1],c[2],r+6) then path={a,m,c} end
        end
      else
        if depth>2 then return false end
        path=o.space.route(a[1],a[2],c[1],c[2],r+7)
        if not path or #path>5 then return false end
        stat.detours=stat.detours+1
      end
      local v={}
      for i,q in ipairs(path) do
        v[i]={q[1],q[2],r+(s-r)*(i-1)/(#path-1)}
      end
      local axis=b.branch(v,b.mix(ink,bark,R(.02,.56)),.94,.066,r>3)
      if depth<3 and #axis>6 then
        local q=axis[floor(#axis*.64)]
        local angle=(f.right and -2.63 or -.51)+G(-.8,.8)
        local u,t=q[1]+65*cos(angle),q[2]+65*sin(angle)
        if o.space.clear(q[1],q[2],u,t,22) then
          b.twig(q[1],q[2],angle,G(20,43),1.1,2,pine,jade,leaf)
        end
      end
      stat.arcs=stat.arcs+1
      stat.reach=max(stat.reach,abs(c[1]-root[1]))
      return true
    end
    local tips={}
    require("silva-canopy").fork(targets,R,emit,function(q) tips[#tips+1]=q end,root,min(7,(#targets)^.5*.63))
    table.sort(tips,function(a,c) return a[2]>c[2] end)
    for _,q in ipairs(tips) do
      local sunlit=q[2]<p.y+9 and R()<.63
      b.foliage(q[1],q[2],R(.44,1.32),sunlit and moss or pine,
        sunlit and (R()<.36 and lime or leaf) or (R()<.32 and leaf or jade),8)
    end
  end
  return stat
end
-- Grow a small landscape in a lower opening or an enclosed panel. A single
-- ground profile can support several canopies, but never crosses a text rule.
function M.floor(o,b,foreground)
  if #o.sites==0 then return end
  local f=o.forest
  local ink,pine,jade,moss,leaf,lime,sun,mist,blue,bark,rust,gold=table.unpack(b.colors)
  local R=b.random(o.seed+(foreground and 8910 or 1634))
  local clear,free=o.space.clear,o.space.free
  local paper={251,250,217}
  local rows={}
  for _,p in ipairs(o.sites) do
    local y=p.base-.064*p.h
    local row
    for _,q in ipairs(rows) do
      if abs(y-q.y)<.16*p.h and clear(p.x,y,q.left,q.y,9) then row=q;break end
    end
    if not row then
      row={left=p.x,right=p.x,y=y,h=p.h}
      rows[#rows+1]=row
    end
    local span=min(p.h*.55,p.r*1.62)
    row.h=max(row.h,p.h)
    for dir=-1,1,2 do
      for d=4,span,4 do
        local u=p.x+dir*d
        if not clear(p.x,y,u,row.y,11) then break end
        row.left=min(row.left,u)
        row.right=max(row.right,u)
      end
    end
  end
  for _,q in ipairs(rows) do
    local y,h=q.y,q.h
    local left,right=q.left,q.right
    if f.profile then
      local x=f.x(f.typical*.57)
      if clear(x,y,left,y,10) then left,right=min(left,x),max(right,x) end
    end
    local z=h/290
    local n=max(1,ceil((right-left)/max(3,z*6)))
    local phase=R(0,6.28)
    for i=0,n do
      local u=i/n
      local x=left+(right-left)*u
      local fade=min(1,4*u,4*(1-u))^.6
      local light=exp(-((u-.42-.17*cos(phase))/.18)^2)
      local base=y+z*(sin(11*u+phase)*4+cos(20*u)*3)
      local tone=sin(8*u+phase)*.19+.54
      if not foreground then
        -- Bands of watery silhouettes separated by a strip of warm paper.
        for layer=1,2 do
          local len=h*fade*(.50+.15*cos(8*u+phase)+.054*sin(23*u)+R(-.1,.14))*(layer==1 and 1 or .61)
          local X,Y=x+R(-14,14)*z,base-len
          if len>14 and clear(x,base,X,Y,11) then
            local c=b.mix(blue,layer==1 and mist or jade,R(.18,.8))
            c=b.mix(c,paper,(layer==1 and .36 or .05)+.47*light)
            for j=0,4 do
              b.cloud(X,Y+len*j*.20,R(9,26)*z,b.mix(c,mist,R(0,.55)),layer==1 and .28 or .37)
            end
            b.branch({{x,base,2.8*z},{x,base-len*.38,1.7*z},{X,Y,.14}},c,.65,.039)
            for j=1,4 do
              local t=R(.43,.87)
              local a=x+(X-x)*t
              local v=base-len*t
              local l=R(9,28)*z*(-1)^j
              b.branch({{a,v,.93*z},{a+l,v-len*.19,.12}},c,.58,.069)
              b.cloud(a+l,v-len*.2,R(9,21)*z,b.mix(c,leaf,R(0,.37)),.47)
            end
          end
        end
      else
        -- The near bank has a darker waterline and slivers of exposed ochre.
        local size=z*(.38+.62*fade)
        for k=1,6 do
          local X=x+R(-11,11)*z
          local Y=base+R(-6,21)*z*fade
          if free(X,Y)>6 then
            b.dab(X,Y,R(9,39)*size,R(1,8)*size,R(-.12,.12),b.mix(pine,k==1 and gold or blue,R()),R(.16,.69),.39)
          end
        end
        local rise=z*fade*(18+12*sin(u*16)+R(-5,18))
        if free(x,base-rise)>12 then
          b.foliage(x,base-rise*.54,size*R(.58,1.33),ink,jade,9)
          b.foliage(x,base-rise,size*R(.32,.93),jade,R()<tone and leaf or moss,7)
          for j=1,6 do
            local a=x+R(-12,12)*z
            b.mark(a,base-rise+R(-11,5)*z,R(-2.8,-.2),R(3,12)*z,R()<.38 and lime or moss,.8)
          end
        end
      end
    end
  end
end

return M
