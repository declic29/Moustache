-- src/render/tilemap.lua — Rendu de la grille de tuiles par blocs (SpriteBatch) avec autotiling.
-- Chaque bloc de 16×16 cases est un SpriteBatch construit une fois, puis reconstruit seulement si
-- une case change (porte ouverte, mur révélé, éboulement : invalidate). Seuls les blocs visibles
-- sont dessinés. Les variantes de décor dépendent de la position (hachage) : identiques à chaque visite.
local bit = require("bit")
local GridMap = require("src.game.grid_map")

local Tilemap = {}
Tilemap.__index = Tilemap

local CHUNK = 16

-- Hachage rapide de position (rendu uniquement, pas de génération)
local function phash(x, y, salt)
  local h = bit.bxor(x * 73856093, y * 19349663, salt * 83492791)
  h = bit.bxor(h, bit.rshift(h, 13))
  h = bit.band(h * 1274126177, 0x7FFFFFFF)
  return h % 100
end

local function is_wallish(code)
  return code == GridMap.WALL or code == GridMap.SECRET
end

function Tilemap.new(map, set)
  local self = setmetatable({}, Tilemap)
  self.map, self.set = map, set
  self.ts = set.def.tile_size
  self.cw = math.ceil(map.w / CHUNK)
  self.ch = math.ceil(map.h / CHUNK)
  self.chunks = {}
  self.dirty = {}
  self.torches = {}       -- torches murales décoratives (animées, sources de lumière)
  self.rubble = {}        -- cases effondrées (Mission 08)
  for i = 1, self.cw * self.ch do self.dirty[i] = true end
  self:find_torches()
  return self
end

function Tilemap:find_torches()
  local map = self.map
  self.torches = {}
  for ty = 1, map.h - 2 do
    for tx = 1, map.w - 2 do
      if is_wallish(map:get(tx, ty)) and map:get(tx, ty) ~= GridMap.SECRET
         and not map:is_solid(tx, ty + 1) and phash(tx, ty, 9) < 7 then
        local last = self.torches[#self.torches]
        if not last or last.ty ~= ty or tx - last.tx > 3 then -- pas deux torches côte à côte
          self.torches[#self.torches + 1] = { tx = tx, ty = ty }
        end
      end
    end
  end
end

-- À appeler quand une case change ; les voisins aussi (l'autotiling dépend d'eux)
function Tilemap:invalidate(tx, ty)
  for dy = -1, 1 do
    for dx = -1, 1 do
      local cx = math.floor((tx + dx) / CHUNK)
      local cy = math.floor((ty + dy) / CHUNK)
      if cx >= 0 and cy >= 0 and cx < self.cw and cy < self.ch then
        self.dirty[cy * self.cw + cx + 1] = true
      end
    end
  end
end

function Tilemap:set_rubble(tx, ty)
  self.rubble[ty * self.map.w + tx + 1] = true
  self:invalidate(tx, ty)
end

function Tilemap:build_chunk(cx, cy)
  local set, def, map, ts = self.set, self.set.def, self.map, self.ts
  local index = cy * self.cw + cx + 1
  local batch = self.chunks[index]
  if not batch then
    batch = love.graphics.newSpriteBatch(set.tiles, CHUNK * CHUNK * 3, "static")
    self.chunks[index] = batch
  else
    batch:clear()
  end
  local q = set.quad
  local function add(cell, x, y)
    batch:add(q("tiles", cell[1], cell[2]), x, y)
  end

  for ty = cy * CHUNK, math.min(map.h, (cy + 1) * CHUNK) - 1 do
    for tx = cx * CHUNK, math.min(map.w, (cx + 1) * CHUNK) - 1 do
      local x, y = tx * ts, ty * ts
      local code = map:get(tx, ty)
      if is_wallish(code) then
        local mask = 0
        if is_wallish(map:get(tx, ty - 1)) then mask = mask + 1 end
        if is_wallish(map:get(tx + 1, ty)) then mask = mask + 2 end
        if is_wallish(map:get(tx, ty + 1)) then mask = mask + 4 end
        if is_wallish(map:get(tx - 1, ty)) then mask = mask + 8 end
        add({ mask, def.wall_row }, x, y)
        local face = mask < 4 or (mask >= 8 and mask < 12) -- voisin sud ouvert : face visible
        if face then
          if code == GridMap.SECRET then
            add(def.secret_crack, x, y)
          elseif phash(tx, ty, 3) < 22 then
            add(def.vines[phash(tx, ty, 4) % 2 + 1], x, y)
          end
        end
      else
        if code == GridMap.DOOR then
          add(def.door_closed, x, y)
        elseif code == GridMap.EXIT then
          add(def.exit, x, y)
        elseif code == GridMap.ENTRANCE then
          add(def.entrance, x, y)
        else
          local h = phash(tx, ty, 1)
          local v
          if h < 60 then v = h % 3 + 1 elseif h < 72 then v = 4 + h % 2
          elseif h < 84 then v = 6 + h % 2 elseif h < 90 then v = 8 else v = 1 end
          add(def.floor[v], x, y)
          if phash(tx, ty, 2) < 6 then add(def.decor[phash(tx, ty, 5) % 4 + 1], x, y) end
        end
        -- Ombre portée des murs au nord et à l'ouest
        local north = is_wallish(map:get(tx, ty - 1))
        local west = is_wallish(map:get(tx - 1, ty))
        if north and west then add(def.shadow_corner, x, y)
        elseif north then add(def.shadow_top, x, y)
        elseif west then add(def.shadow_left, x, y) end
        if self.rubble[ty * map.w + tx + 1] then add(def.rubble, x, y) end
      end
    end
  end
  batch:flush()
  self.dirty[index] = false
end

-- Dessine les blocs visibles. cam_x, cam_y : coin haut-gauche de la vue en pixels logiques.
function Tilemap:draw(cam_x, cam_y, view_w, view_h)
  local span = CHUNK * self.ts
  local cx0 = math.max(0, math.floor(cam_x / span))
  local cy0 = math.max(0, math.floor(cam_y / span))
  local cx1 = math.min(self.cw - 1, math.floor((cam_x + view_w) / span))
  local cy1 = math.min(self.ch - 1, math.floor((cam_y + view_h) / span))
  love.graphics.setColor(1, 1, 1, 1)
  for cy = cy0, cy1 do
    for cx = cx0, cx1 do
      local index = cy * self.cw + cx + 1
      if self.dirty[index] then self:build_chunk(cx, cy) end
      love.graphics.draw(self.chunks[index], -cam_x, -cam_y)
    end
  end
end

-- Torches animées (dessinées après les blocs, avant les entités)
function Tilemap:draw_torches(cam_x, cam_y, view_w, view_h, time)
  local def, ts, q = self.set.def, self.ts, self.set.quad
  local frame = math.floor(time * 6) % 2 + 1
  for _, t in ipairs(self.torches) do
    local x, y = t.tx * ts - cam_x, t.ty * ts - cam_y
    if x > -ts and y > -ts and x < view_w and y < view_h then
      local cell = def.torch[(frame + t.tx) % 2 + 1]
      love.graphics.draw(self.set.tiles, q("tiles", cell[1], cell[2]), x, y)
    end
  end
end

function Tilemap:release()
  for _, b in pairs(self.chunks) do b:release() end -- libération : ordre sans effet
  self.chunks = {}
end

return Tilemap
