-- src/game/grid_map.lua — Carte en grille de tuiles (Lua pur).
-- Codes de tuiles partagés avec src/gen/grid.lua. Hors carte = mur.
local GridMap = {}
GridMap.__index = GridMap

GridMap.FLOOR = 0
GridMap.WALL = 1
GridMap.DOOR = 2      -- porte verrouillée (solide ; devient DOOR_OPEN une fois ouverte)
GridMap.SECRET = 3    -- mur secret (solide ; devient FLOOR une fois révélé)
GridMap.EXIT = 4
GridMap.ENTRANCE = 5
GridMap.DOOR_OPEN = 6 -- porte ouverte (état de jeu, jamais stocké dans la structure du temple)
GridMap.SPIKES = 7    -- pics levés (herse d'un verrou à dalle, ou piège qui se referme) : solide
GridMap.SPIKES_DOWN = 8 -- pics baissés (état de jeu) : franchissable
GridMap.PIT = 9       -- sol fragile effondré (état de jeu, Mission 07) : infranchissable un moment
GridMap.RUBBLE = 10   -- éboulement de l'évasion (état de jeu, Mission 08) : infranchissable
GridMap.CHASM = 11    -- gouffre (06/12/2026) : infranchissable, mais ne cache pas la vue
GridMap.BRIDGE = 12   -- pont de corde au-dessus du gouffre : franchissable
GridMap.WATER = 13    -- eau d'une rivière (06/12/2026) : franchissable à gué, plus lentement

local SOLID = { [1] = true, [2] = true, [3] = true, [7] = true, [9] = true, [10] = true, [11] = true }
-- Cases qui arrêtent le regard (découverte des sorties, réveil des serpents) : le vide n'en fait pas partie
local OPAQUE = { [1] = true, [2] = true, [3] = true, [7] = true, [9] = true, [10] = true }

function GridMap.new(w, h, tile_size)
  local self = setmetatable({}, GridMap)
  self.w, self.h = w, h
  self.tile_size = tile_size or 16
  self.tiles = {}
  for i = 1, w * h do
    self.tiles[i] = GridMap.FLOOR
  end
  self.markers = {}
  return self
end

-- Construit une carte depuis des lignes ASCII : '#' mur, '.' sol, autre lettre = marqueur sur du sol.
function GridMap.from_ascii(lines, tile_size)
  local h = #lines
  local w = 0
  for i = 1, h do
    w = math.max(w, #lines[i])
  end
  local self = GridMap.new(w, h, tile_size)
  for ty = 0, h - 1 do
    local line = lines[ty + 1]
    for tx = 0, w - 1 do
      local c = line:sub(tx + 1, tx + 1)
      if c == "#" or c == "" or c == " " then
        self:set(tx, ty, GridMap.WALL)
      elseif c ~= "." then
        self.markers[#self.markers + 1] = { char = c, tx = tx, ty = ty }
      end
    end
  end
  return self
end

function GridMap:get(tx, ty)
  if tx < 0 or ty < 0 or tx >= self.w or ty >= self.h then
    return GridMap.WALL
  end
  return self.tiles[ty * self.w + tx + 1]
end

function GridMap:set(tx, ty, value)
  if tx >= 0 and ty >= 0 and tx < self.w and ty < self.h then
    self.tiles[ty * self.w + tx + 1] = value
  end
end

function GridMap:is_solid(tx, ty)
  return SOLID[self:get(tx, ty)] == true
end

function GridMap:blocks_sight(tx, ty)
  return OPAQUE[self:get(tx, ty)] == true
end

-- Carte jouable à partir d'un temple généré (src/gen/generator.lua). Les tuiles sont copiées.
function GridMap.from_temple(t, tile_size)
  local self = GridMap.new(t.size, t.size, tile_size)
  for i = 1, #t.tiles do self.tiles[i] = t.tiles[i] end
  self.temple = t
  -- Départ : une case à l'intérieur depuis l'entrée (l'entrée est sur le bord de la carte)
  local inward = { N = { 0, 1 }, S = { 0, -1 }, W = { 1, 0 }, E = { -1, 0 } }
  local d = inward[t.entrance.side] or { 0, 0 }
  self.markers[1] = { char = "P", tx = t.entrance.tx + d[1], ty = t.entrance.ty + d[2] }
  return self
end

function GridMap:find_marker(char)
  for i = 1, #self.markers do
    if self.markers[i].char == char then
      return self.markers[i]
    end
  end
  return nil
end

function GridMap:pixel_size()
  return self.w * self.tile_size, self.h * self.tile_size
end

return GridMap
