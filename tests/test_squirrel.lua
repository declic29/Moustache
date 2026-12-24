-- tests/test_squirrel.lua — L'écureuil qui danse (22/12/2026) : un par labyrinthe, dans la 1re salle au
-- trésor, sur une case libre, toujours la même pour un temple donné.
local h = require("tests.helpers")
local generator = require("src.gen.generator")
local GridMap = require("src.game.grid_map")
local squirrel = require("src.game.squirrel")

return {
  { name = "écureuil : dans la 1re salle au trésor, case libre, même case à chaque fois", fn = function()
    local n = 0
    for _, world in ipairs({ "jungle", "souterrain", "egypte" }) do
      for d = 1, 5 do
        for seed = 1, 6 do
          local t = generator.generate(seed * 31 + d, d, world ~= "jungle" and { world = world } or nil)
          local map = GridMap.from_temple(t, 16)
          local sq = squirrel.place(t, map)
          h.is_true(sq ~= nil, world .. " " .. d .. " : un écureuil")
          local room = t.rooms[t.vaults[1].room]
          h.is_true(sq.tx >= room.x and sq.tx < room.x + room.w and sq.ty >= room.y and sq.ty < room.y + room.h,
            "dans la salle au trésor")
          h.is_true(not map:is_solid(sq.tx, sq.ty), "case praticable")
          for _, g in ipairs(t.gold) do h.is_true(not (g.tx == sq.tx and g.ty == sq.ty), "pas sur une pièce") end
          local again = squirrel.place(t, map)
          h.is_true(again.tx == sq.tx and again.ty == sq.ty, "même case")
          n = n + 1
        end
      end
    end
    h.is_true(n == 90, "90 temples")
  end },
  { name = "écureuil : pas dans le labyrinthe bonus", fn = function()
    h.is_true(squirrel.place({ bonus = true, vaults = {}, rooms = {} }) == nil, "bonus")
  end },
  { name = "écureuil : seulement dans le 3e labyrinthe de la jungle (23/12/2026)", fn = function()
    h.is_true(squirrel.here("jungle", 2), "3e de la jungle")
    for _, r in ipairs({ 0, 1, 3, 4 }) do h.is_true(not squirrel.here("jungle", r), "pas au rang " .. r) end
    h.is_true(not squirrel.here("souterrain", 2) and not squirrel.here("egypte", 2), "pas dans les autres mondes")
  end },
}
