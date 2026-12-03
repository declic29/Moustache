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
  self.canopy = {}        -- deuxième couche par bloc : grands arbres (dessinée après toutes les bases)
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
          -- Par tronçons de 3 cases, la lisière laisse place à un muret de ruine
          local ruin = phash(math.floor(tx / 3), ty, 6) < 30
          if ruin then add(def.ruin_face[tx % 2 + 1], x, y) end
          if code ~= GridMap.SECRET and phash(tx, ty, 3) < 18 then
            add(def.vines[phash(tx, ty, 4) % 2 + 1], x, y)
          end
        end
        -- Mur secret : fissure toujours visible (indice pour la fouille), face ou dessus
        if code == GridMap.SECRET then add(def.secret_crack, x, y) end
      else
        if code == GridMap.DOOR then
          add(def.door_closed, x, y)
        elseif code == GridMap.DOOR_OPEN then
          add(def.door_open, x, y)
        elseif code == GridMap.EXIT then
          add(def.exit, x, y)
        elseif code == GridMap.ENTRANCE then
          add(def.entrance, x, y)
        else
          local h = phash(tx, ty, 1)
          local v
          if h < 80 then v = h % 3 + 1 elseif h < 87 then v = 4 + h % 2
          elseif h < 96 then v = 6 + h % 2 elseif h < 98 then v = 8 else v = 1 end
          add(def.floor[v], x, y)
          if phash(tx, ty, 2) < 9 then add(def.decor[phash(tx, ty, 5) % #def.decor + 1], x, y) end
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

  -- Couche canopée : grands arbres sur une grille de 3 cases, uniquement en jungle pleine
  -- (les 3×3 cases autour sont des murs) pour ne jamais recouvrir le sol ni le joueur
  local canopy = self.canopy[index]
  if not canopy then
    canopy = love.graphics.newSpriteBatch(set.tiles, 64, "static")
    self.canopy[index] = canopy
  else
    canopy:clear()
  end
  for ty = cy * CHUNK, math.min(map.h, (cy + 1) * CHUNK) - 1 do
    for tx = cx * CHUNK, math.min(map.w, (cx + 1) * CHUNK) - 1 do
      -- Grille de 3 cases en quinconce (une rangée sur deux décalée)
      local stagger = (math.floor(ty / 3) % 2 == 0) and 1 or 2
      if tx % 3 == stagger and ty % 3 == 1 and phash(tx, ty, 8) < 90 then
        local function solid_area(radius)
          for dy = -radius, radius do
            for dx = -radius, radius do
              if not is_wallish(map:get(tx + dx, ty + dy)) then return false end
            end
          end
          return true
        end
        if solid_area(1) then
          -- Léger désordre de position, seulement si la jungle continue au-delà (jamais sur le sol)
          local jx, jy = 0, 0
          if solid_area(2) then
            jx = phash(tx, ty, 12) % 11 - 5
            jy = phash(tx, ty, 13) % 11 - 5
          end
          local r = def.trees[phash(tx, ty, 10) % #def.trees + 1]
          canopy:add(set.quad_px("tiles", r[1], r[2], r[3], r[4]), (tx - 1) * ts + jx, (ty - 1) * ts + jy)
        end
      end
    end
  end
  canopy:flush()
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
  for cy = cy0, cy1 do
    for cx = cx0, cx1 do
      love.graphics.draw(self.canopy[cy * self.cw + cx + 1], -cam_x, -cam_y)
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
  for _, b in pairs(self.canopy) do b:release() end
  self.chunks, self.canopy = {}, {}
end

return Tilemap
