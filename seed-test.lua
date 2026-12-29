-- texlua seed-test.lua
local painter=require('silva-paint')
local function paint(n)
  return painter.render{height=560,width=450,palette="glade",seed=n}
end
local a=paint(17)
assert(a==paint(17),"unstable seed")
assert(a~=paint(18),"changing the seed has no effect")
print("Silva: repeatability and seed variation passed")
