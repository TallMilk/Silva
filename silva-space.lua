-- A conservative four-unit lattice, independent of print resolution.
-- Zero denotes a protected cell. Positive values are chamfer distances.
local floor,ceil,min,max,abs,sqrt=math.floor,math.ceil,math.min,math.max,math.abs,math.sqrt
local M={}
function M.new(width)
  local n,m=ceil(width/4),250
  local d={}
  for k=1,n*m do d[k]=2000 end
  local function protect(x,y,w,h)
    for j=max(0,floor(y/4)),min(m-1,floor((y+h)/4)) do
      for i=max(0,floor(x/4)),min(n-1,floor((x+w)/4)) do d[1+i+j*n]=0 end
    end
  end
  local function finish()
    for step=-1,1,2 do
      for j=step==1 and 0 or m-1,step==1 and m-1 or 0,step do
        for i=step==1 and 0 or n-1,step==1 and n-1 or 0,step do
          local k=1+j*n+i
          if i-step>=0 and i-step<n then d[k]=min(d[k],d[k-step]+4) end
          if j-step>=0 and j-step<m then
            local l=k-n*step
            d[k]=min(d[k],d[l]+4,i>0 and d[l-1]+5.65 or 2000,i<n-1 and d[l+1]+5.65 or 2000)
          end
        end
      end
    end
    local key={}
    for k=1,n*m do key[k]=d[k]==0 and "0" or "1" end
    return table.concat(key)
  end
  local function free(x,y)
    if x<0 or x>=width or y<0 or y>=1000 then return 0 end
    return d[1+floor(x/4)+floor(y/4)*n]
  end
  local function clear(x,y,X,Y,r)
    local count=ceil(max(abs(X-x),abs(Y-y))/2)+1
    for j=0,count do
      if free(x+(X-x)*j/count,y+(Y-y)*j/count)<=r then return false end
    end
    return true
  end
  local function sites(count,side)
    return require('silva-sites')(width,free,clear,count,side)
  end
  -- Flood from a bud. Backtrack through open cells, then remove waypoints
  -- only where a straight brush stroke still clears the protected region.
  local function route(x,y,X,Y,r)
    if clear(x,y,X,Y,r) then return {{x,y},{X,Y}} end
    local start=1+floor(x/4)+n*floor(y/4)
    local goal=1+floor(X/4)+n*floor(Y/4)
    local parent,queue={[start]=0},{start}
    local a=1
    local moves={1,-n,-1,n,1-n,-1-n,1+n,-1+n}
    while a<=#queue and not parent[goal] do
      local k=queue[a];a=a+1
      for _,v in ipairs(moves) do
        local l=k+v
        if d[l] and d[l]>r+4 and not parent[l] and abs((l-1)%n-(k-1)%n)<=1 then
          queue[#queue+1]=l; parent[l]=k
        end
      end
    end
    if not parent[goal] then return end
    local rev={{X,Y}}
    local k=goal
    while k~=start do
      k=parent[k];rev[#rev+1]={2+4*((k-1)%n),2+4*floor((k-1)/n)}
    end
    local p={{x,y}}
    local i=#rev
    while i>1 do
      local t=p[#p]
      local j=1
      while j<i and not clear(t[1],t[2],rev[j][1],rev[j][2],r) do j=j+1 end
      if j==i then return end
      p[#p+1]=rev[j]; i=j
    end
    return p
  end
  return {protect=protect,finish=finish,free=free,clear=clear,route=route,sites=sites}
end
return M
