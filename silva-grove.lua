-- Connected stands and layered brushwork for the document-first renderer.
local canopy=require("silva-canopy")
local M={names={"oak","birch","spruce","willow","cherry"}}
local min,max,abs,ceil,floor,cos,sin,sqrt,pi=math.min,math.max,math.abs,math.ceil,math.floor,math.cos,math.sin,math.sqrt,math.pi
function M.grow(o,b)
  local ink,pine,jade,moss,leaf,lime,sun,mist,blue,bark,rust,gold=table.unpack(b.colors)
  local dab,branch,mark,cloud,mix,stroke=b.dab,b.branch,b.mark,b.cloud,b.mix,b.stroke
  local free,clear=o.space.free,o.space.clear
  local trees,links=canopy.plan(o,b.random,M.names)
  local report={}
  local R=b.random(o.seed+4159)
  -- Shared ground, distant saplings, and herbaceous growth connect neighbours.
  for _,link in ipairs(links) do
    local a,c=trees[link[1]],trees[link[2]]
    local h=min(a.h,c.h)
    local z=h/680
    for j=1,70 do
      local u=R()
      local x,y=a.x+(c.x-a.x)*u,a.y+(c.y-a.y)*u+R(-6,6)*z-11*z*sin(8*u)
      local height=h*(.26+.41*(1-sin(pi*u))+.11*cos(12*u)) * R(.69,1.45)
      local color=mix(blue,leaf,R(.13,.77))
      if clear(x,y,x,y-height,5) then
        cloud(x,y-height*.81,h*R(.063,.19),mix(mist,color,R()),R(.11,.31))
        local lean=R(-.068,.068)*h
        if j%3==0 then
          local wood=mix(color,{250,250,233},R(.12,.37))
          branch({{x,y,z*4.6},{x+.39*lean,y-height*.57,z*2.3},{x+lean,y-height,.09}},wood,.76,.037)
          for k=-1,1,2 do
            branch({{x+.39*lean,y-height*.57,z},{x+lean+k*h*.087,y-height*.88,.1}},wood,.47,.062)
          end
        end
      end
      -- A low, darker second storey breaks the wash into saplings.
      if j%4==0 then
        local length=h*R(.12,.32)
        local X,Y=x+R(-.07,.07)*h,y-length
        if clear(x,y,X,Y,10) then
          local shadow=mix(blue,pine,R())
          branch({{x,y,3.3*z},{(x+X)*.5,y-length*.56,2*z},{X,Y,.35*z}},shadow,.65,.046)
          for m=1,9 do
            local leafX,leafY=X+R(-34,34)*z,Y+R(-28,39)*z
            local tint=mix(shadow,moss,R(.05,.73))
            cloud(leafX,leafY,R(10,31)*z,tint,.51)
            for k=1,9 do mark(leafX+R(-16,16)*z,leafY+R(-10,10)*z,R(-3,3),R(4,15)*z,tint,.72) end
          end
        end
      end
      dab(x,y,R(18,68)*z,R(3,11)*z,R(-.12,.12),mix(moss,blue,R()),R(.19,.55),.39)
      cloud(x,y-R(3,32)*z,R(9,40)*z,mix(jade,moss,R()),R(.42,.87))
      local a=R(-2.9,-.32)
      local l=R(16,63)*z
      for k=1,10 do
        local t=k/10
        local X,Y=x+l*t*cos(a),y+l*(t*sin(a)-.26*sin(pi*t))
        mark(X,Y,a+(-1)^k*R(.56,1.22),l*.24*sin(pi*t),mix(pine,lime,R()),.86)
      end
      for k=1,13 do mark(x+R(-12,12)*z,y,R(-2.65,-.39),R(6,36)*z,mix(pine,leaf,R()),.66) end
    end
  end
  -- Paint shorter companions first. All crown decisions precede painting.
  local order={}
  for i in ipairs(trees) do order[i]=i end
  table.sort(order,function(i,j) return trees[i].h<trees[j].h or trees[i].h==trees[j].h and i>j end)
  for _,index in ipairs(order) do
    local tree=trees[index]
    local name,h,G=tree.name,tree.h,tree.G
    local seed=o.seed+index*100003
    R=b.random(seed+7319)
    b.stream(seed+5264)
    local x0,y0=tree.x,tree.y
    local z=min(1.28,max(.145,h/670))
    local s=min(z,tree.rx/148)
    local r=min(h*tree.style.girth,tree.site.r*.24)
    local pink,birch,willow=name=="cherry",name=="birch",name=="willow"
    local wood=mix(ink,bark,R(.34,.91))
    local dark,mid,lit,bright=pine,jade,leaf,lime
    if pink then
      dark,mid,lit,bright={99,38,55},{192,72,99},{247,152,152},{255,234,204}
      wood={63,35,50}
    elseif birch then dark,mid,lit,bright=pine,moss,leaf,lime
    elseif willow then dark,mid,lit,bright=pine,mix(moss,jade,.47),leaf,lime
    elseif name=="spruce" then dark,mid,lit,bright=ink,pine,jade,mist end
    local function color(v)
      if v<.38 then return mix(dark,mid,max(0,v/.38)) end
      if v<.79 then return mix(mid,lit,(v-.38)/.41) end
      return mix(lit,bright,min(1,(v-.79)/.21))
    end
    local stat={species=name,x=x0,y=y0,arcs=0,detours=0,reach=0,shaded=tree.lost}
    report[index]=stat
    local function jitter() return (R()+R()+R()-1.5)*1.81 end
    local function willowSpray(x,y,k,tone)
      local drift=R(-.27,.28)
      local length=R(.085,.34)*h
      local points={{x,y,.94*s}}
      for j=1,ceil(length/(6*s)) do
        drift=drift*.92+R(-.093,.092)
        x,y=x+drift*6*s,y+6*s
        if free(x,y)<6 then break end
        points[#points+1]={x,y,.42*s}
        local a=pi*.5-drift+(-1)^j*R(.19,.7)
        local l=R(4,10)*s
        dab(x+cos(a)*l,y+sin(a)*l,l,s*R(.58,1.98),a,color(tone+R(-.13,.22)),R(.44,.95),.31)
      end
      if #points>1 then stroke(points,color(tone-.1),.82) end
    end
    local function leaves(p)
      local x,y,tone=p[1],p[2],p[3]
      local rad=s*R(14,34)*(birch and .72 or 1)
      cloud(x,y+rad*.2,rad*1.19,color(tone-.22),.67)
      for j=1,21 do
        local dx,dy=jitter()*rad*.76,jitter()*rad*.47
        local u,v=x+dx,y+dy
        local light=tone+(.124*dx-.41*dy)/rad+R(-.21,.25)
        local shade=color(light+.035)
        dab(u,v,rad*R(.15,.64),rad*R(.11,.41),R(-.95,.95),shade,R(.28,.74),.42)
        for k=1,6 do
          local a=R(-pi,pi)
          local X,Y=u+jitter()*rad*.21,v+jitter()*rad*.17
          local c=color(light+R(-.16,.27))
          if pink then
            local size=R(.9,4.7)*s
            dab(X,Y,size,size*.84,a,c,R(.43,.93),.39)
            if k==1 then dab(X,Y,size*.31,size*.31,0,gold,.8,.16) end
          else
            mark(X,Y,a,R(2.1,10.6)*s,c,R(.35,.93))
          end
        end
      end
      if willow then
        for j=1,4 do willowSpray(x+R(-14,14)*s,y,j,tone+R(-.09,.14)) end
      end
    end
    -- Finish the skeleton before painting. Unreachable buds must not
    -- leave floating foliage behind an obstruction.
    local segments,connected={},{}
    local function underpaint()
      for _,p in ipairs(tree.targets) do
        if connected[p] then
          cloud(p[1],p[2]+s*11,s*R(18,42),color(p[3]-.19),R(.22,.55))
        end
      end
      for i=1,30 do
        local u=x0+jitter()*tree.rx*.33
        dab(u,y0+jitter()*s*6,s*R(23,97),s*R(3,14),R(-.12,.13),mix(moss,blue,R()),R(.14,.46),.44)
      end
    end
    local function draw(path,rad)
      local trunk=branch(path,wood,.96,birch and .025 or .051,rad>3)
      if birch and rad>1.3 then
        local inner={}
        for j,q in ipairs(trunk) do inner[j]={q[1]+q[3]*.09,q[2],q[3]*R(.65,.91)} end
        stroke(inner,{244,236,207},.95)
        for i=1,ceil(#trunk*.58) do
          local q=trunk[floor(R(1,#trunk))]
          dab(q[1]+R(-.85,.85)*q[3],q[2],R(.24,.81)*q[3],R(.3,1.4)*s,R(-.26,.19),wood,.84,.32)
        end
      end
    end
    local function segment(a,c,w,v,depth)
      local x,y,X,Y=a[1],a[2],c[1],c[2]
      local d=sqrt((X-x)^2+(Y-y)^2)
      if d<.02 then return true end
      local route
      if clear(x,y,X,Y,w+4) then route={a,c}
      elseif depth<4 and d>h*.082 then route=o.space.route(x,y,X,Y,w+6) end
      if not route then return false end
      local len=0
      for j=2,#route do len=len+sqrt((route[j][1]-route[j-1][1])^2+(route[j][2]-route[j-1][2])^2) end
      if len>1.6*d then return false end
      if #route>2 then stat.detours=stat.detours+1 end
      local path={{x,y,w}}
      local done=0
      for j=2,#route do
        local dx,dy=route[j][1]-x,route[j][2]-y
        local length=sqrt(dx*dx+dy*dy)
        local arch=G(-.17,.17)
        local n=max(2,ceil(length/(29*z)))
        for l=1,n do
          local f=l/n
          local bend=(arch+G(-.041,.041))*sin(pi*f)
          local u=x+dx*f-dy*bend
          local t=y+dy*f+dx*bend
          local prev=path[#path]
          if not clear(prev[1],prev[2],u,t,w+3) or not clear(u,t,x+dx,y+dy,w+3) then
            u,t=x+dx*f,y+dy*f
          end
          path[#path+1]={u,t,w+(v-w)*(done+length*f)/len}
        end
        x,y=x+dx,y+dy;done=done+length
      end
      segments[#segments+1]={path,w}
      stat.arcs=stat.arcs+1
      stat.reach=max(stat.reach,abs(X-x0))
      return true
    end
    local tips={}
    local function tip(p) tips[#tips+1]=p;connected[p]=true end
    if name=="spruce" then
      underpaint()
      -- A straight leader carries successively shorter whorls.
      local axis={}
      for i=0,40 do
        local u=i/40
        local x=x0+(tree.cx-x0)*u*.4
        local y=y0-.9*h*u
        if free(x,y)<8 then x=x0 end
        axis[i+1]={x,y,r*(1.03-u)}
      end
      draw(axis,r)
      for tier=1,33 do
        for dir=-1,1,2 do
          local i=min(40,5+tier+floor(G(-.4,1.6)))
          local q=axis[i]
          local length=tree.rx*(1.065-i/41)^.82*G(.64,1.16)
          local path={{q[1],q[2],r*.31}}
          local angle=G(-.05,.34)
          for j=1,24 do
            local t=j/24
            local x=q[1]+length*dir*t
            local y=q[2]+length*(angle*t+.13*sin(pi*t))
            if free(x,y)<9 then break end
            path[#path+1]={x,y,r*.32*(1.04-t)}
            local a=dir==1 and R(.29,1.37) or R(1.96,2.9)
            local l=R(12,39)*s*(1.17-t*.72)
            local v=R(.12,.55)+t*.16
            dab(x,y,l,l*.47,a,color(v),.6,.39)
            for k=1,14 do
              local u=k/14
              mark(x+l*cos(a)*u,y+l*sin(a)*u,a+R(-1.43,1.43),R(5,16)*s,color(v+R(-.22,.2)),.83)
            end
            stat.reach=max(stat.reach,abs(x-x0))
          end
          if #path>1 then stroke(path,wood,.68);stat.arcs=stat.arcs+1 end
        end
      end
      for i=1,52 do
        local p=axis[floor(R(36,41.99))]
        mark(p[1],p[2],R(-2.9,-.24),R(5,26)*s,color(R(.16,.75)),.95)
      end
    else
      -- Split the trunk into off-axis scaffolds. Forks start at staggered
      -- heights and subdivide again according to their own local bud clouds.
      local axis={}
      local phase=G(0,6.28)
      local top=birch and .69 or willow and .43 or G(.374,.47)
      for j=0,16 do
        local t=j/16
        local y=y0-top*h*t
        local x=x0+(tree.cx-x0)*t*.65+sin(phase+5.7*t)*min(tree.rx*.11,h*.042)*sin(t*pi)
        if free(x,y)<r+6 then x=x0 end
        axis[j+1]={x,y,r*(.64+.35*(1-t)+.61*math.exp(-18*t))}
      end
      local groups={{},{},{},{},{}}
      for _,p in ipairs(tree.targets) do
        local u=(p[1]-tree.cx)/tree.rx
        local k=u<-.55 and 1 or u<-.17 and 2 or u<.16 and 3 or u<.53 and 4 or 5
        groups[k][#groups[k]+1]=p
      end
      for j,points in ipairs(groups) do
        local rank=abs(j-3)
        local attach=rank==0 and 17 or floor(G(14,17)-rank*G(.78,1.78))
        if birch and rank>0 then attach=floor(G(2,9)) end
        local size=r*sqrt(#points/max(1,#tree.targets))*1.03
        canopy.fork(points,G,segment,tip,axis[attach],size)
      end
      underpaint()
      draw(axis,r)
      for _,edge in ipairs(segments) do draw(edge[1],edge[2]) end
      table.sort(tips,function(a,c) return a[2]>c[2] or a[2]==c[2] and a[1]<c[1] end)
      for _,p in ipairs(tips) do
        -- Backlit lower sprays have gaps. The exposed upper crown gets
        -- finer, brighter outer leaves and stronger highlights.
        local v=(p[2]-tree.cy)/tree.ry
        if v<.2 or G()>.39 then leaves(p) end
      end
    end
    for k=1,6 do
      local dx=R(-79,79)*s
      branch({{x0,y0-31*s,r*.43},{x0+dx*.35,y0-4*s,r*.32},{x0+dx,y0+R(-3,9)*s,.1}},wood,.79,.066)
    end
    for i=1,53 do
      local u=jitter()*min(tree.site.r,h*.22)*.76
      local x,y=x0+u,y0+jitter()*s*8
      if free(x,y)>7 and clear(x0,y0,x,y,6) then
        cloud(x,y-s*6,R(6,28)*s,mix(pine,moss,R()),.72)
        for j=1,12 do
          mark(x+R(-6,6)*s,y,R(-2.93,-.11),R(4,29)*s,mix(pine,leaf,R()),R(.52,.97))
        end
      end
    end
  end
  return report
end
return M
