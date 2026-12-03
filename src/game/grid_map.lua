-- src/game/grid_map.lua — Carte en grille de tuiles (Lua pur).
-- Tuiles : 0 = sol, 1 = mur. Hors carte = mur.
local GridMap = {}
GridMap.__index = GridMap

GridMap.FLOOR = 0
GridMap.WALL = 1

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
  return self:get(tx, ty) == GridMap.WALL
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
