-- tests/test_sarcophagus.lua — La momie rigolote du sarcophage (23/12/2026) : seulement dans le 3e
-- labyrinthe visité de l'Égypte, contre le mur du haut d'une salle ordinaire ; fermé, puis s'ouvre quand
-- le chat approche, puis V de la victoire en boucle.
local h = require("tests.helpers")
local generator = require("src.gen.generator")
local GridMap = require("src.game.grid_map")
local Sarcophagus = require("src.game.sarcophagus")

return {
  { name = "sarcophage : seulement au 3e temple visité de l'Égypte", fn = function()
    local t = generator.generate(9, 3, { world = "egypte" })
    local map = GridMap.from_temple(t, 16)
    h.is_true(Sarcophagus.new(t, map, "egypte", 2) ~= nil, "Égypte, 3e temple")
    h.is_true(Sarcophagus.new(t, map, "egypte", 1) == nil, "Égypte, 2e temple : non")
    h.is_true(Sarcophagus.new(t, map, "egypte", 3) == nil, "Égypte, 4e temple : non")
    h.is_true(Sarcophagus.new(t, map, "souterrain", 2) == nil, "Souterrain : non")
  end },
  { name = "sarcophage : bien placé, s'ouvre quand le chat approche, puis V de la victoire", fn = function()
    for d = 1, 5 do
      for seed = 1, 6 do
        local t = generator.generate(seed * 17 + d, d, { world = "egypte" })
        local map = GridMap.from_temple(t, 16)
        local sg = Sarcophagus.new(t, map, "egypte", 2)
        h.is_true(sg ~= nil, "un sarcophage")
        h.is_true(not map:is_solid(sg.tx, sg.ty), "case praticable")
        for _, g in ipairs(t.gold) do h.is_true(not (g.tx == sg.tx and g.ty == sg.ty), "pas sur une pièce") end
        local far = (sg.tx + 0.5) * 16 + 16 * 8
        h.is_true(sg:update(0.5, far, (sg.ty + 0.5) * 16) == nil and sg:frame() == 1, "chat loin : fermé")
        h.is_true(sg:update(0.016, (sg.tx + 0.5) * 16 + 16 * 2, (sg.ty + 0.5) * 16) == "wake", "chat près : il s'ouvre")
        local last = 1
        for _ = 1, 90 do
          sg:update(1 / 60, 0, 0)
          h.is_true(sg:frame() >= last or sg.state == "victory", "les images avancent")
          last = sg:frame()
        end
        h.is_true(sg.state == "victory" and sg:frame() >= 13, "V de la victoire")
      end
    end
  end },
}
