-- tests/test_runaway_chest.lua — Le coffre rigolo qui s'enfuit (23/12/2026) : seulement au Souterrain, dans
-- la 1re salle secrète ; il attend tant que le mur est fermé, détale quand le chat le voit, ne quitte
-- jamais le sol praticable et ne s'arrête jamais.
local h = require("tests.helpers")
local generator = require("src.gen.generator")
local GridMap = require("src.game.grid_map")
local Runaway = require("src.game.runaway_chest")

local function lcg()
  local s = 1
  return function(n) s = (s * 1103515245 + 12345) % 2147483648 return s % n + 1 end
end

return {
  { name = "coffre qui s'enfuit : seulement au Souterrain", fn = function()
    for _, w in ipairs({ "jungle", "egypte" }) do
      local t = generator.generate(7, 3, w ~= "jungle" and { world = w } or nil)
      h.is_true(Runaway.new(t, GridMap.from_temple(t, 16), w, lcg()) == nil, w .. " : pas de coffre")
    end
  end },
  { name = "coffre qui s'enfuit : attend, détale quand le chat le voit, reste sur le sol", fn = function()
    for d = 1, 5 do
      for seed = 1, 4 do
        local t = generator.generate(seed * 13 + d, d, { world = "souterrain" })
        local map = GridMap.from_temple(t, 16)
        local rc = Runaway.new(t, map, "souterrain", lcg())
        h.is_true(rc ~= nil, "un coffre")
        local room = t.rooms[t.secrets[1].room]
        local tx, ty = rc:tile()
        h.is_true(tx >= room.x and tx < room.x + room.w and ty >= room.y and ty < room.y + room.h, "dans la salle secrète")
        -- chat dans la salle, sur une case voisine praticable
        local px, py
        for _, o in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { -1, -1 } }) do
          if not px and rc:walkable(tx + o[1], ty + o[2]) then px, py = (tx + o[1] + 0.5) * 16, (ty + o[2] + 0.5) * 16 end
        end
        h.is_true(px ~= nil, "case voisine")
        h.is_true(rc:update(0.1, px, py, false) == nil and rc.state == "wait", "mur fermé : il attend")
        h.is_true(rc:update(0.1, px, py, true) == "seen" and rc.state == "run", "vu : il détale")
        local x0, y0, moved = rc.x, rc.y, 0
        for _ = 1, 600 do
          local ox, oy = rc.x, rc.y
          rc:update(1 / 60, px, py, true)
          moved = moved + math.sqrt((rc.x - ox) ^ 2 + (rc.y - oy) ^ 2)
          local cx, cy = rc:tile()
          h.is_true(rc:walkable(cx, cy), "toujours sur le sol praticable")
        end
        h.is_true(moved > 16 * 20, "il court sans s'arrêter")
        h.is_true(x0 ~= rc.x or y0 ~= rc.y, "il est parti")
      end
    end
  end },
}
