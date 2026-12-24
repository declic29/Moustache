-- src/gen/pyramid.lua — L'intérieur de la pyramide (23/12/2026, demande du développeur). Lua pur.
-- Niveau final de l'Égypte, ouvert sur la carte quand les 5 temples égyptiens sont réussis. Plan dessiné
-- à la main (toujours le même), seul l'ordre des leviers change d'une partie à l'autre :
--   - grande salle d'entrée (entrée en bas) avec 4 leviers dorés au diamant ;
--   - grand escalier doré à rambarde de cristal qui monte en diagonale vers le haut à droite
--     (une case vers le haut pour deux vers la droite, la pente de la rambarde du développeur) ;
--   - en haut, une plateforme avec le coffre félin précieux ;
--   - au-dessus de la plateforme, un mur fragile : il s'écroule quand le chat prend le sceptre et
--     découvre un couloir qui mène à la grande porte à patte de chat (elle ne s'ouvre qu'avec le
--     sceptre), puis à la sortie.
-- Ni piège, ni monstre, ni clé, ni pièce : une énigme (leviers dans le bon ordre, par essais et
-- erreurs : un mauvais levier les remet tous en haut).
-- Le temple produit a la même forme que ceux du générateur (src/gen/generator.lua), plus un champ
-- pyramid (positions de l'escalier, des leviers, du coffre, du mur fragile et de la porte).
local grid = require("src.gen.grid")
local rng = require("src.core.rng")

local pyramid = {}

pyramid.VERSION = 1
pyramid.SIZE = 42

-- Pente de l'escalier : une case vers le haut pour deux vers la droite
local STAIR = { x0 = 19, x1 = 33, y0 = 30, thick = 4 }

local function stair_center(x) return STAIR.y0 - math.floor((x - STAIR.x0) / 2) end

function pyramid.build(seed)
  local N = pyramid.SIZE
  local tiles = {}
  for i = 1, N * N do tiles[i] = grid.WALL end
  local function set(x, y, v) tiles[y * N + x + 1] = v end
  local function rect(x0, y0, x1, y1, v)
    for y = y0, y1 do for x = x0, x1 do set(x, y, v) end end
  end
  -- grande salle (16 × 12) et entrée en bas
  local hall = { id = 1, x = 3, y = 22, w = 16, h = 12, role = "entrance" }
  rect(hall.x, hall.y, hall.x + hall.w - 1, hall.y + hall.h - 1, grid.FLOOR)
  local entrance = { room = 1, tx = 10, ty = 34, side = "S" }
  set(entrance.tx, entrance.ty, grid.ENTRANCE)
  -- escalier en diagonale
  local stairs = {}
  for x = STAIR.x0, STAIR.x1 do
    local yc = stair_center(x)
    for y = yc - STAIR.thick + 1, yc do
      set(x, y, grid.FLOOR)
      stairs[#stairs + 1] = { x, y }
    end
  end
  -- plateforme en haut (7 × 10) avec le coffre
  local top = { id = 2, x = 33, y = 14, w = 7, h = 10, role = "treasure" }
  rect(top.x, top.y, top.x + top.w - 1, top.y + top.h - 1, grid.FLOOR)
  local chest = { tx = 36, ty = 15 }
  -- mur fragile (reste un mur tant que le sceptre n'est pas pris), couloir, porte à patte, sortie
  local wall = { { 35, 13 }, { 36, 13 }, { 37, 13 } }
  local corridor = { id = 3, x = 35, y = 7, w = 3, h = 6, role = "exit" }
  rect(corridor.x, corridor.y, corridor.x + corridor.w - 1, corridor.y + corridor.h - 1, grid.FLOOR)
  local door = { { 35, 6 }, { 36, 6 }, { 37, 6 } }
  for _, d in ipairs(door) do set(d[1], d[2], grid.DOOR) end
  rect(35, 4, 37, 5, grid.FLOOR)
  local exit = { id = 1, room = 3, side = "N", tx = 36, ty = 3 }
  set(exit.tx, exit.ty, grid.EXIT)
  -- 4 leviers dans la grande salle, un ordre secret tiré de la graine de la partie
  local levers = { { tx = 5, ty = 23 }, { tx = 16, ty = 23 }, { tx = 5, ty = 31 }, { tx = 16, ty = 31 } }
  local order = { 1, 2, 3, 4 }
  local r = rng.new(rng.hash32(seed or 0, 4747))
  for i = 4, 2, -1 do
    local j = r:int(1, i)
    order[i], order[j] = order[j], order[i]
  end
  return {
    seed = seed, generator_version = 0, difficulty = 5, attempt = 0,
    w = N, h = N, size = N,
    tiles = tiles,
    rooms = { hall, top, corridor },
    edges = {},
    entrance = entrance,
    exits = { exit },
    treasure = { tx = chest.tx, ty = chest.ty }, treasure_room = 2,
    doors = {}, locks = {}, secrets = {}, gold = {}, chests = {}, relics = {}, traps = {}, creatures = {},
    plates = {}, vaults = {}, chasms = {}, rivers = {},
    collapse_plan = { countdown = 60, events = {} },
    world = "egypte",
    pyramid = {
      version = pyramid.VERSION,
      stairs = stairs, stair = { x0 = STAIR.x0, x1 = STAIR.x1, y0 = STAIR.y0, thick = STAIR.thick },
      levers = levers, order = order,
      chest = chest, wall = wall, door = door,
    },
  }
end

pyramid.stair_center = stair_center

return pyramid
