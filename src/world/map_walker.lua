-- src/world/map_walker.lua — Déplacement du chat sur la carte du monde (Mission 09, demande du
-- développeur du 06/12/2026) : le chat suit les chemins balisés entre les temples découverts.
-- Lua pur. Coordonnées : pixels de l'image de la carte (indépendantes de l'écran).
--   pos(id) → x, y : position d'un temple ; paths : liste de { id_a, id_b } (chemins tracés).
-- Au repos sur un temple, pousser dans la direction d'un chemin l'y engage ; sur un chemin, seule
-- la composante de la poussée le long du chemin fait avancer (ou reculer).
local MapWalker = {}
MapWalker.__index = MapWalker

local START_COS = 0.5    -- pousser à moins de 60° d'un chemin pour s'y engager
local DEAD = 0.15        -- poussée trop faible : rien ne bouge

function MapWalker.new(node_id)
  return setmetatable({ at = node_id, a = nil, b = nil, t = 0 }, MapWalker)
end

local function dir(pos, a, b)
  local ax, ay = pos(a)
  local bx, by = pos(b)
  local dx, dy = bx - ax, by - ay
  local len = math.sqrt(dx * dx + dy * dy)
  if len < 1e-6 then return 0, 0, 0 end
  return dx / len, dy / len, len
end

-- Position actuelle (pixels de la carte)
function MapWalker:position(pos)
  if self.at then return pos(self.at) end
  local ax, ay = pos(self.a)
  local bx, by = pos(self.b)
  return ax + (bx - ax) * self.t, ay + (by - ay) * self.t
end

-- Temple le plus proche (celui où l'on est, sinon le bout du chemin le plus proche)
function MapWalker:nearest()
  if self.at then return self.at end
  return self.t < 0.5 and self.a or self.b
end

-- Avance de dt secondes avec la poussée (ix, iy) (longueur ≤ 1) à speed px/s.
-- Retourne le déplacement effectué (dx, dy) et le temple atteint s'il y en a un.
function MapWalker:update(dt, ix, iy, paths, pos, speed)
  local mag = math.sqrt(ix * ix + iy * iy)
  if mag < DEAD then return 0, 0, nil end
  if mag > 1 then ix, iy, mag = ix / mag, iy / mag, 1 end
  if self.at then
    local best, best_dot
    for _, p in ipairs(paths) do
      local other = (p[1] == self.at and p[2]) or (p[2] == self.at and p[1]) or nil
      if other then
        local dx, dy = dir(pos, self.at, other)
        local d = (ix * dx + iy * dy) / mag
        if d > START_COS and (not best_dot or d > best_dot) then best, best_dot = other, d end
      end
    end
    if not best then return 0, 0, nil end
    self.a, self.b, self.t, self.at = self.at, best, 0, nil
  end
  local dx, dy, len = dir(pos, self.a, self.b)
  if len == 0 then
    self.at = self.a
    return 0, 0, self.at
  end
  local along = ix * dx + iy * dy -- avance (> 0) ou recul (< 0) le long du chemin
  local before = self.t
  self.t = self.t + along * speed * dt / len
  local arrived = nil
  if self.t >= 1 then self.t, self.at, arrived = 1, self.b, self.b
  elseif self.t <= 0 then self.t, self.at, arrived = 0, self.a, self.a end
  local moved = (self.t - before) * len
  if arrived then self.a, self.b, self.t = nil, nil, 0 end
  return dx * moved, dy * moved, arrived
end

return MapWalker
