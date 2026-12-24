-- src/game/runaway_chest.lua — Le coffre rigolo qui s'enfuit (23/12/2026, demande du développeur). Lua pur.
-- Dans les donjons du Souterrain seulement : un coffre à pattes attend dans la 1re salle secrète (celle au
-- mur fissuré). Dès que le chat le voit (mur ouvert, coffre à moins de 6 cases et en vue), il détale et
-- court au hasard dans tout le labyrinthe, sans jamais s'arrêter. Impossible à attraper : il va plus vite
-- que le chat, et dès que le chat s'approche à moins de 3 cases, il repart vers une case loin de lui.
-- Si le chat le coince quand même (cul-de-sac), il lui file entre les pattes : pas de collision entre eux,
-- il repart ailleurs et le chat dit « Raté ! » (événement "slip").
-- Simple décor animé : il ne bloque pas le passage et ne donne rien.
-- Il ne passe que sur le sol (portes ouvertes et pics baissés compris), jamais sur l'entrée, une sortie
-- ou un gouffre (le pont, oui). Sa position n'est pas gardée : à chaque visite il recommence dans sa
-- salle secrète.
local GridMap = require("src.game.grid_map")

local Runaway = {}
Runaway.__index = Runaway

Runaway.SPEED = 118        -- px/s (le chat : 96)
Runaway.SIGHT_TILES = 6    -- il « voit » le chat à cette distance, en ligne de vue
Runaway.FLEE_TILES = 3     -- le chat trop près : il change de cap
Runaway.FAR_TILES = 7      -- ses destinations sont au moins à cette distance du chat

local WALKABLE = { [GridMap.FLOOR] = true, [GridMap.DOOR_OPEN] = true, [GridMap.SPIKES_DOWN] = true }

-- rng : fonction(n) → entier 1..n (love.math.random en jeu, un tirage fixe dans les tests)
function Runaway.new(temple, map, world_id, rng)
  if world_id ~= "souterrain" or temple.bonus then return nil end
  local s = temple.secrets and temple.secrets[1]
  local room = s and temple.rooms and temple.rooms[s.room]
  if not room then return nil end
  local self = setmetatable({}, Runaway)
  self.map, self.ts = map, map.tile_size
  self.secret = 1
  self.rng = rng or function(n) return math.random(n) end
  -- gouffres (le pont excepté)
  self.pit = {}
  for _, c in ipairs(temple.chasms or {}) do
    for y = c.y, c.y + c.h - 1 do
      for x = c.x, c.x + c.w - 1 do
        local b = c.bridge
        if not (b and x >= b.tx and x < b.tx + b.w and y >= b.ty and y < b.ty + b.h) then
          self.pit[y * map.w + x] = true
        end
      end
    end
  end
  -- départ : case libre au milieu de la salle secrète (pas sur son coffre)
  local busy = {}
  for _, c in ipairs(temple.chests or {}) do busy[c.ty * map.w + c.tx] = true end
  local cx, cy = room.x + (room.w - 1) / 2, room.y + (room.h - 1) / 2
  local best, best_d
  for y = room.y, room.y + room.h - 1 do
    for x = room.x, room.x + room.w - 1 do
      if self:walkable(x, y) and not busy[y * map.w + x] then
        local d = (x - cx) ^ 2 + (y - cy) ^ 2
        if not best_d or d < best_d - 1e-9 then best, best_d = { x, y }, d end
      end
    end
  end
  if not best then return nil end
  self.x, self.y = (best[1] + 0.5) * self.ts, (best[2] + 0.5) * self.ts
  self.state = "wait"   -- "wait" (pas encore vu) puis "run"
  self.facing = 1       -- 1 : vers la droite, -1 : vers la gauche
  self.path, self.step = nil, 0
  self.retarget = 0
  return self
end

function Runaway:walkable(tx, ty)
  return WALKABLE[self.map:get(tx, ty)] == true and not self.pit[ty * self.map.w + tx]
end

function Runaway:tile() return math.floor(self.x / self.ts), math.floor(self.y / self.ts) end

-- Ligne de vue entre deux cases (rien d'opaque entre elles)
local function line_of_sight(map, x0, y0, x1, y1)
  local dx, dy = math.abs(x1 - x0), math.abs(y1 - y0)
  local sx, sy = x0 < x1 and 1 or -1, y0 < y1 and 1 or -1
  local err, x, y = dx - dy, x0, y0
  while not (x == x1 and y == y1) do
    if not (x == x0 and y == y0) and map:blocks_sight(x, y) then return false end
    local e2 = 2 * err
    if e2 > -dy then err = err - dy; x = x + sx end
    if e2 < dx then err = err + dx; y = y + sy end
  end
  return true
end

-- Nouvelle destination : case praticable atteignable, loin du chat ; chemin le plus court (largeur d'abord)
function Runaway:pick_target(px, py)
  local map, w = self.map, self.map.w
  local sx, sy = self:tile()
  if not self:walkable(sx, sy) then return end
  local ptx, pty = math.floor(px / self.ts), math.floor(py / self.ts)
  local prev, queue, head = { [sy * w + sx] = -1 }, { sy * w + sx }, 1
  local far, any = {}, {}
  while head <= #queue do
    local k = queue[head]; head = head + 1
    local x, y = k % w, math.floor(k / w)
    local d2 = (x - ptx) ^ 2 + (y - pty) ^ 2
    if d2 >= Runaway.FAR_TILES ^ 2 then far[#far + 1] = k end
    any[#any + 1] = k
    for _, n in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
      local nx, ny = x + n[1], y + n[2]
      local nk = ny * w + nx
      if prev[nk] == nil and self:walkable(nx, ny) then
        prev[nk] = k
        queue[#queue + 1] = nk
      end
    end
  end
  local pool = #far > 0 and far or any
  if #pool <= 1 then return end
  local goal = pool[self.rng(#pool)]
  local path, k = {}, goal
  while k ~= -1 and k ~= nil do
    table.insert(path, 1, { (k % w + 0.5) * self.ts, (math.floor(k / w) + 0.5) * self.ts })
    k = prev[k]
  end
  self.path, self.step = path, 2
end

-- À chaque pas. secret_open : le mur fissuré de sa salle est ouvert. Retourne "seen" la première fois
-- que le chat le voit, "slip" quand il file entre les pattes du chat (pour les répliques du chat).
function Runaway:update(dt, px, py, secret_open)
  local ts = self.ts
  local dx, dy = px - self.x, py - self.y
  local d = math.sqrt(dx * dx + dy * dy)
  local event
  if self.state == "wait" then
    if not secret_open or d > Runaway.SIGHT_TILES * ts then return nil end
    local tx, ty = self:tile()
    if not line_of_sight(self.map, tx, ty, math.floor(px / ts), math.floor(py / ts)) then return nil end
    self.state = "run"
    self.facing = dx < 0 and 1 or -1 -- il part à l'opposé du chat
    self:pick_target(px, py)
    event = "seen"
  end
  self.retarget = math.max(0, self.retarget - dt)
  self.slip_cd = math.max(0, (self.slip_cd or 0) - dt)
  if d < 0.6 * ts and self.slip_cd <= 0 then -- coincé : il passe entre les pattes du chat
    self.slip_cd = 3
    self:pick_target(px, py)
    self.retarget = 0.6
    event = event or "slip"
  end
  if d < Runaway.FLEE_TILES * ts and self.retarget <= 0 then
    self:pick_target(px, py) -- le chat approche : nouveau cap, loin de lui
    self.retarget = 0.6
  end
  if not self.path or self.step > #self.path then self:pick_target(px, py) end
  local left = Runaway.SPEED * dt
  while self.path and self.step <= #self.path and left > 0 do
    local p = self.path[self.step]
    local ex, ey = p[1] - self.x, p[2] - self.y
    local dist = math.sqrt(ex * ex + ey * ey)
    if dist <= left then
      self.x, self.y = p[1], p[2]
      left = left - dist
      self.step = self.step + 1
      -- une porte qui se ferme ou des pics qui se lèvent devant lui : il change de route
      local nxt = self.path[self.step]
      if nxt and not self:walkable(math.floor(nxt[1] / ts), math.floor(nxt[2] / ts)) then
        self.path = nil
      end
    else
      self.x, self.y = self.x + ex / dist * left, self.y + ey / dist * left
      if math.abs(ex) > 0.5 then self.facing = ex > 0 and 1 or -1 end
      left = 0
    end
  end
  return event
end

return Runaway
