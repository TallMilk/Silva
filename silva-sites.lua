-- Find planting sites in the remaining paper, with no margin assumptions.
-- A candidate needs both a stem corridor and a connected, light-filled crown.
local min,max,abs,floor,sqrt=math.min,math.max,math.abs,math.floor,math.sqrt
return function(width,free,clear,count,side)
  local candidates,chosen={},{}
  -- Cap height by local crown width. This keeps an unused strip down the
  -- side of a full page from winning over a generous opening lower down.
  for x=18,width-15,8 do
    local ceiling
    for y=6,1006,4 do
      if free(x,y)>=16 then
        ceiling=ceiling or y
      elseif ceiling then
        local base=y-11
        local maxh=base-ceiling-4
        if maxh>=86 then
          local best
          for _,h0 in ipairs({maxh,740,560,420,320,242,184,138,104,86}) do
            if h0<=maxh then
              local h=h0
              local total,left,right,room=0,0,0,0
              for j=1,6 do
                local v=base-h*(.33+j*.092)
                local function run(dir)
                  local length=0
                  for k=8,h*.50,8 do
                    if free(x+dir*k,v)<13 then break end
                    length=k
                  end
                  return length
                end
                local l,r=run(-1),run(1)
                total=total+sqrt((l+10)*(r+10))
                room=room+min(free(x,v),x,width-x,h*.5)
                left,right=left+l,right+r
              end
              local radius=total/6
              if radius>=26 and radius>=h*.147 and room/6>=19 and (min(x,width-x)>=h*.235 or (side and side~="auto" and x<width*.25 and x>h*.095)) then
                local score=h^.84*radius^.94*(.74+.26*min(1,room/(6*radius)))
                local border=min(x,width-x)
                score=score*min(1,.32+border/(h*.60))
                if base<245 then score=score*(.67+.37*x/width) end
                if side and side~="auto" then score=score*(1+.89*(1-x/width)) end
                if not best or score>best.score then
                  best={x=x,top=base-h,base=base,h=h,r=min(170,radius),score=score,
                    bias=(right-left)/(left+right+1)}
                end
              end
            end
          end
          if best then candidates[#candidates+1]=best end
        end
        ceiling=nil
      end
    end
  end
  for i=1,count do
    local best,score
    for _,q in ipairs(candidates) do
      local s=q.score
      local together=false
      for _,p in ipairs(chosen) do
        local dx=abs(q.x-p.x)
        local shared=abs(q.base-p.base)<min(p.h,q.h)*.23 and
          clear(q.x,q.base-8,p.x,p.base-8,6)
        local overlap=min(p.base,q.base)-max(p.top,q.top)
        if overlap>0 then
          local sep=max(52,(p.r+q.r)*(shared and .74 or 1.05))
          if dx<sep then s=0;break end
          if shared and dx<(p.r+q.r)*1.48 then together=true end
        end
      end
      if together then s=s*1.44 end
      if i>1 and s<chosen[1].score*.073 then s=0 end
      if s>0 and (not best or s>score) then best,score=q,s end
    end
    if not best then break end
    chosen[i]=best
  end
  return chosen
end
