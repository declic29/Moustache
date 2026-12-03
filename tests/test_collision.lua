local h = require("tests.helpers")
local GridMap = require("src.game.grid_map")
local collision = require("src.game.collision")

local function room()
  return GridMap.from_ascii({
    "##########",
    "#........#",
    "#........#",
    "#...##...#",
    "#........#",
    "##########",
  }, 16)
end

return {
  { name = "arrêt net contre un mur à droite", fn = function()
    local m = room()
    local x, _, bx = collision.move(m, 100, 24, 5, 4, 100, 0)
    h.is_true(bx, "bloqué")
    h.near(x, 9 * 16 - 5, 1e-9, "contact exact")
  end },
  { name = "pas de traversée à très grande vitesse", fn = function()
    local m = room()
    local x = collision.move(m, 24, 72, 5, 4, 1000, 0) -- ligne 4 (y=72) : libre jusqu'au mur extérieur
    h.near(x, 9 * 16 - 5, 1e-9, "arrêt au mur, pas au-delà")
    local x2 = collision.move(m, 24, 56, 5, 4, 1000, 0)  -- ligne 3 : pilier en colonnes 4-5
    h.near(x2, 4 * 16 - 5, 1e-9, "arrêt au pilier")
  end },
  { name = "glissement le long d'un mur en diagonale", fn = function()
    local m = room()
    local x, y, bx, by = collision.move(m, 24, 21, 5, 4, 10, -10)
    h.is_true(not bx and by, "bloqué seulement en Y")
    h.near(x, 34, 1e-9, "X continue"); h.near(y, 20, 1e-9, "Y contre le mur")
  end },
  { name = "décalage d'angle trouvé près d'un coin", fn = function()
    local m = room()
    -- boîte juste au-dessus du pilier (y bas = 48+2), avance vers la droite contre... rien : on teste la verticale
    -- joueur sous le pilier, décalé de 3 px sur la gauche du bord du pilier, montant
    local x, y = 64 - 5 + 3, 64 + 4 + 0.5    -- bord droit de la boîte 3 px dans la colonne du pilier
    local o = collision.corner_offset(m, x, y - 0.5, 5, 4, "y", -1, 6)
    h.is_true(o == -3, "décalage de -3 px attendu, obtenu " .. tostring(o))
  end },
}
