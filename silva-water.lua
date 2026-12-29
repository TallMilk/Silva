-- Shallow wet film on a porous sheet. Mobile subtractive pigment and water
-- live on a coarser grid than the brush texture. Each pair exchanges equal
-- and opposite fluxes. Evaporation removes water only, while settling transfers
-- pigment to an immobile deposit. This is a visual approximation.
local min,max,floor,ceil=math.min,math.max,math.floor,math.ceil
local M={}
function M.solve(w,h,s,channels,free,rand,amount)
  local pitch=2
  local nx,ny=ceil(w/(s*pitch)),ceil(h/(s*pitch))
  local water,perm,wet,active,inside={},{},{},{},{}
  local pigment,deposit,original={{},{},{}},{{},{},{}},{{},{},{}}
  local cells={}
  for j=0,ny-1 do
    for i=0,nx-1 do
      local k=1+i+j*nx
      local x,y=(i+.5)*pitch,(j+.5)*pitch
      local ok=free(x,y)>4
      inside[k]=ok
      local a,b=min(w-1,floor(i*pitch*s)),min(h-1,floor(j*pitch*s))
      local A,B=min(w-1,ceil((i+1)*pitch*s)-1),min(h-1,ceil((j+1)*pitch*s)-1)
      local weight=1/((A-a+1)*(B-b+1))
      local heavy=0
      for c=1,3 do
        local sum,layer=0,channels[c]
        if ok then
          for v=b,B do for l=v*w+a+1,v*w+A+1 do sum=sum+(255-layer[l]) end end
        end
        local p=sum*weight
        pigment[c][k],deposit[c][k],original[c][k]=p,0,p
        heavy=max(heavy,p)
      end
      perm[k]=rand(.56,1)
      water[k]=min(1,heavy/85)*rand(.68,1)
      if heavy>.3 then cells[#cells+1]=k end
    end
  end
  local list={}
  for _,k in ipairs(cells) do
    for j=-2,2 do
      for i=-2,2 do
        local q=k+j*nx+i
        if inside[q] and not active[q] and math.abs((q-1)%nx-(k-1)%nx)<=2 then
          active[q]=true; list[#list+1]=q
        end
      end
    end
  end
  local function exchange(k,l)
    if not active[l] then return end
    local a,b=water[k],water[l]
    local cond=.14*min(perm[k],perm[l])
    local flow=cond*(a-b)
    wet[k],wet[l]=wet[k]-flow,wet[l]+flow
    local diff=cond*.75*min(a,b)
    for c=1,3 do
      local t=pigment[c]
      local flux=diff*(t[k]-t[l])+flow*(flow>0 and t[k] or t[l])*.78
      t[k],t[l]=t[k]-flux,t[l]+flux
    end
  end
  for iteration=1,7 do
    for _,k in ipairs(list) do wet[k]=water[k] end
    for _,k in ipairs(list) do
      if k%nx~=0 then exchange(k,k+1) end
      exchange(k,k+nx)
    end
    for _,k in ipairs(list) do
      local v=max(0,wet[k]-.045/perm[k])
      water[k]=v
      local settle=.048+.34*(1-v)^3
      for c=1,3 do
        local p=pigment[c][k]*settle
        deposit[c][k]=deposit[c][k]+p
        pigment[c][k]=pigment[c][k]-p
      end
    end
  end
  local before,after=0,0
  for c=1,3 do
    for _,k in ipairs(list) do
      local value=pigment[c][k]+deposit[c][k]
      before,after=before+original[c][k],after+value
      deposit[c][k]=(original[c][k]-value)*amount
    end
  end
  local function blend(x,y,r,g,b)
    local u,v=min(nx-1.001,max(0,x/pitch-.5)),min(ny-1.001,max(0,y/pitch-.5))
    local i,j=floor(u),floor(v)
    local k=1+i+j*nx
    u,v=u-i,v-j
    local function delta(t)
      return (t[k]*(1-u)+t[k+1]*u)*(1-v)+(t[k+nx]*(1-u)+t[k+nx+1]*u)*v
    end
    return r+delta(deposit[1]),g+delta(deposit[2]),b+delta(deposit[3])
  end
  return blend,before,after
end
return M
