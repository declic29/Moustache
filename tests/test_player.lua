local h = require("tests.helpers")
local GridMap = require("src.game.grid_map")
local Player = require("src.game.player")
local cfg = require("data.player")

local function open_map()
  local lines = {}
  for i = 1, 30 do lines[i] = (i == 1 or i == 30) and string.rep("#", 30) or "#" .. string.rep(".", 28) .. "#" end
  return GridMap.from_ascii(lines, 16)
end

local STEP = 1 / 60

return {
  { name = "accélération progressive jusqu'à la vitesse max", fn = function()
    local m, p = open_map(), Player.new(100, 100)
    p:update(STEP, 1, 0, m)
    h.is_true(p:speed() < cfg.max_speed, "pas instantané")
    for _ = 1, 60 do p:update(STEP, 1, 0, m) end
    h.near(p:speed(), cfg.max_speed, 1e-6, "vitesse max")
  end },
  { name = "diagonale : même vitesse max qu'en ligne droite", fn = function()
    local m, p = open_map(), Player.new(200, 200)
    local d = math.sqrt(0.5)
    for _ = 1, 60 do p:update(STEP, d, d, m) end
    h.near(p:speed(), cfg.max_speed, 1e-6, "vitesse diagonale")
  end },
  { name = "décélération progressive jusqu'à l'arrêt", fn = function()
    local m, p = open_map(), Player.new(100, 100)
    for _ = 1, 60 do p:update(STEP, 1, 0, m) end
    p:update(STEP, 0, 0, m)
    h.is_true(p:speed() > 0, "pas d'arrêt instantané")
    for _ = 1, 30 do p:update(STEP, 0, 0, m) end
    h.near(p:speed(), 0, 1e-9, "arrêt")
  end },
  { name = "8 directions", fn = function()
    local m, p = open_map(), Player.new(200, 200)
    local cases = { {1,0,"E"}, {0,1,"S"}, {-1,0,"O"}, {0,-1,"N"}, {0.7,0.7,"SE"}, {-0.7,0.7,"SO"}, {-0.7,-0.7,"NO"}, {0.7,-0.7,"NE"} }
    for _, c in ipairs(cases) do
      p:update(STEP, c[1], c[2], m)
      h.is_true(p:direction_name() == c[3], "attendu " .. c[3] .. ", obtenu " .. p:direction_name())
    end
  end },
  { name = "glissement d'angle : contourne un coin de 3 px", fn = function()
    local m = GridMap.from_ascii({
      "##########",
      "#........#",
      "#........#",
      "#...##...#",
      "#........#",
      "#........#",
      "##########",
    }, 16)
    -- Joueur sous le pilier, sa boîte dépasse de 3 px dans la colonne du pilier ; il monte tout droit.
    local p = Player.new(64 - 5 + 3, 4 * 16 + 4 + 8)
    for _ = 1, 90 do p:update(STEP, 0, -1, m) end
    h.is_true(p.y < 3 * 16, "a dépassé le pilier en glissant (y=" .. p.y .. ")")
  end },
  { name = "saut de joie : durée, arrêt du déplacement, pas de cumul", fn = function()
    local m, p = open_map(), Player.new(100, 100)
    for _ = 1, 60 do p:update(STEP, 1, 0, m) end
    p:celebrate()
    h.is_true(p:jump_progress() == 0, "début du saut")
    local x0 = p.x
    for _ = 1, 30 do p:update(STEP, 1, 0, m) end
    h.is_true(cfg.celebrate_locks_movement == false or p:speed() < cfg.max_speed, "le joueur ralentit pendant le saut")
    p:celebrate() -- ne relance pas un saut en cours
    for _ = 1, 40 do p:update(STEP, 0, 0, m) end
    h.is_true(p:jump_progress() == 0, "saut terminé")
    h.is_true(p.x > x0, "position cohérente")
  end },
  { name = "jamais dans un mur après 2000 pas aléatoires", fn = function()
    local m = GridMap.from_ascii({
      "############",
      "#....#.....#",
      "#.##.#.###.#",
      "#.#......#.#",
      "#...##.#...#",
      "############",
    }, 16)
    local collision = require("src.game.collision")
    local p = Player.new(24, 24)
    local seed = 12345
    local function rnd() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
    local ix, iy = 0, 0
    for i = 1, 2000 do
      if i % 20 == 0 then
        local a = rnd() * 2 * math.pi; local amp = rnd()
        ix, iy = math.cos(a) * amp, math.sin(a) * amp
      end
      p:update(STEP, ix, iy, m)
      h.is_true(not collision.box_blocked(m, p.x, p.y, p.hw, p.hh), "dans un mur au pas " .. i)
    end
  end },
  { name = "casque d'armure : vitesse maximale réduite (speed_mult)", fn = function()
    local m, p = open_map(), Player.new(100, 100)
    p.speed_mult = 0.88
    for _ = 1, 60 do p:update(1 / 60, 1, 0, m) end
    h.near(p:speed(), cfg.max_speed * 0.88, 1e-6, "88 % de la vitesse max")
  end },
}
