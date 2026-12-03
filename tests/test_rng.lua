local h = require("tests.helpers")
local rng = require("src.core.rng")

return {
  { name = "mul32 exacte (contrôle avec grands nombres)", fn = function()
    h.is_true(rng.mul32(0xFFFFFFFF, 0xFFFFFFFF) == 1, "(-1)*(-1) mod 2^32 = 1")
    h.is_true(rng.mul32(0x85EBCA6B, 2) == (0x85EBCA6B * 2) % 4294967296, "petit facteur")
    h.is_true(rng.mul32(123456789, 987654321) == 4227814277, "valeur de référence")
  end },
  { name = "même graine → même suite", fn = function()
    local a, b = rng.new(42), rng.new(42)
    for _ = 1, 1000 do h.is_true(a:next_u32() == b:next_u32(), "divergence") end
  end },
  { name = "graines différentes → suites différentes", fn = function()
    local a, b = rng.new(1), rng.new(2)
    local same = 0
    for _ = 1, 100 do if a:next_u32() == b:next_u32() then same = same + 1 end end
    h.is_true(same == 0, "suites identiques")
  end },
  { name = "sorties dans [0, 2^32) et entières", fn = function()
    local r = rng.new(7)
    for _ = 1, 10000 do
      local x = r:next_u32()
      h.is_true(x >= 0 and x < 4294967296 and x == math.floor(x), "hors bornes : " .. x)
    end
  end },
  { name = "int(a, b) couvre l'intervalle sans en sortir", fn = function()
    local r = rng.new(9)
    local seen = {}
    for _ = 1, 5000 do
      local v = r:int(3, 8)
      h.is_true(v >= 3 and v <= 8, "hors intervalle")
      seen[v] = (seen[v] or 0) + 1
    end
    for v = 3, 8 do h.is_true((seen[v] or 0) > 650, "répartition déséquilibrée pour " .. v) end
  end },
  { name = "hash32 stable et sensible aux entrées", fn = function()
    h.is_true(rng.hash32(1, "temple") == rng.hash32(1, "temple"), "stabilité")
    h.is_true(rng.hash32(1, "temple") ~= rng.hash32(2, "temple"), "sensibilité entier")
    h.is_true(rng.hash32(1, "temple") ~= rng.hash32(1, "templf"), "sensibilité chaîne")
  end },
}
