-- tests/test_market.lua — Marché de la carte (23/12/2026) : bourse, prix qui montent, un objet de chaque,
-- vies (9 au plus), sac vidé à l'entrée du labyrinthe suivant.
local h = require("tests.helpers")
local market = require("src.progression.market")

local function prog(gold) return { gold_total = gold, relics = {}, lives = { jungle = 7 } } end
local CTX = { world = "jungle", max_lives = 9 }

return {
  { name = "marché : la bourse baisse, le prix monte à chaque achat", fn = function()
    local p = prog(200)
    local first = market.price(p, "compass")
    h.is_true(market.buy(p, "compass", CTX), "achat")
    h.eq(market.purse(p), 200 - first, "bourse")
    h.eq(p.gold_total, 200, "l'or ramassé ne bouge pas (tableaux de fin)")
    h.eq(market.price(p, "compass"), first + market.by_id.compass.step, "prix en hausse")
    local ok, why = market.buy(p, "compass", CTX)
    h.is_true(not ok and why == "owned", "un seul à la fois")
    market.take(p)
    h.is_true(market.buy(p, "compass", CTX), "rachetable une fois utilisé")
  end },
  { name = "marché : pas assez de pièces", fn = function()
    local p = prog(10)
    local ok, why = market.buy(p, "map", CTX)
    h.is_true(not ok and why == "poor", "trop cher")
    h.eq(market.purse(p), 10, "rien payé")
  end },
  { name = "marché : une vie de plus, 9 au plus", fn = function()
    local p = prog(1000)
    h.is_true(market.buy(p, "life", CTX), "vie achetée")
    h.eq(p.lives.jungle, 8, "8 vies")
    market.buy(p, "life", CTX)
    local ok, why = market.buy(p, "life", CTX)
    h.is_true(not ok and why == "full", "pas plus de 9")
    local ok2, why2 = market.buy(p, "life", { world = "egypte", max_lives = 9 })
    h.is_true(not ok2 and why2 == "full", "monde jamais blessé : déjà 9")
  end },
  { name = "marché : le sac se vide à l'entrée du labyrinthe suivant", fn = function()
    local p = prog(1000)
    for _, id in ipairs({ "antidote", "hourglass", "compass", "map" }) do market.buy(p, id, CTX) end
    local e = market.take(p)
    h.is_true(e.antidote == 1 and e.seconds == 30 and e.compass and e.map_time == 120, "les 4 effets")
    h.eq(market.take(p), nil, "plus rien ensuite")
  end },
  { name = "marché : la boussole reste dans le sac pour un labyrinthe bonus", fn = function()
    local p = prog(1000)
    market.buy(p, "compass", CTX) market.buy(p, "map", CTX)
    local e = market.take(p, { compass = true })
    h.is_true(e.map_time and not e.compass, "carte utilisée, pas la boussole")
    h.is_true(market.has(p, "compass"), "boussole gardée")
  end },
  { name = "marché : calibrage (tout une fois ≈ l'or de 4 labyrinthes)", fn = function()
    local p, sum = prog(0), 0
    for _, it in ipairs(market.items) do sum = sum + market.price(p, it.id) end
    h.is_true(sum >= 140 and sum <= 200, "total " .. sum)
  end },
}
