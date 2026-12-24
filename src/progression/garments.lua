-- src/progression/garments.lua — Vêtements par monde (17/12/2026). Lua pur.
--   of_world(world) : vêtements de ce monde (data/garments.lua, champ world ; absent = jungle)
--   worn(ids, world) : parmi les vêtements trouvés (ids), ceux que le chat porte dans ce monde
--   next_for(ids, world) : prochain vêtement de ce monde pas encore trouvé (nil s'il n'y en a plus)
local list = require("data.garments")

local garments = {}

local function world_of(g) return g.world or "jungle" end

function garments.of_world(world)
  local out = {}
  for _, g in ipairs(list) do
    if world_of(g) == (world or "jungle") then out[#out + 1] = g end
  end
  return out
end

function garments.worn(ids, world)
  local owned, out = {}, {}
  for _, id in ipairs(ids or {}) do owned[id] = true end
  for _, g in ipairs(garments.of_world(world)) do
    if owned[g.id] then out[#out + 1] = g.id end
  end
  return out
end

function garments.next_for(ids, world)
  local owned = {}
  for _, id in ipairs(ids or {}) do owned[id] = true end
  for _, g in ipairs(garments.of_world(world)) do
    if not owned[g.id] then return g end
  end
  return nil
end

return garments
