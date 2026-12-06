-- src/world/map_walker.lua — Déplacement du chat sur la carte du monde (Mission 09, demande du
-- développeur du 06/12/2026) : le chat suit les chemins balisés entre les temples découverts.
-- Lua pur. Coordonnées : pixels de l'image de la carte (indépendantes de l'écran).
--   route(a, b) → liste de points { {x, y}, … } de a vers b (le tracé du chemin sur l'illustration) ;
--   paths : liste de { id_a, id_b } (chemins découverts).
-- Au repos sur un temple, pousser dans la direction d'un chemin l'y engage ; sur un chemin, le chat
-- avance (ou recule) selon la poussée projetée sur la portion de chemin où il se trouve, en suivant
-- les virages. Quand plusieurs chemins partent du même temple par le même tronc (mêmes points), le
-- chat choisit sa branche à la fourche, selon la direction poussée.
local MapWalker = {}
MapWalker.__index = MapWalker

local START_COS = 0.5    -- pousser à moins de 60° d'un chemin pour s'y engager
local DEAD = 0.15        -- poussée trop faible : rien ne bouge

function MapWalker.new(node_id)
  return setmetatable({ at = node_id }, MapWalker)
end

-- Longueurs cumulées d'un tracé
local function measure(pts)
  local cum, total = { 0 }, 0
  for i = 2, #pts do
    local dx, dy = pts[i][1] - pts[i - 1][1], pts[i][2] - pts[i - 1][2]
    total = total + math.sqrt(dx * dx + dy * dy)
    cum[i] = total
  end
  return cum, total
end

-- Segment du tracé à l'abscisse s (dir = +1 : celui qui part de s ; -1 : celui qui arrive à s)
local function segment(self, s, dir)
  local pts, cum = self.pts, self.cum
  for i = 2, #pts do
    if (dir > 0 and s < cum[i]) or (dir < 0 and s <= cum[i] and s > cum[i - 1]) then
      local dx, dy = pts[i][1] - pts[i - 1][1], pts[i][2] - pts[i - 1][2]
      local len = math.sqrt(dx * dx + dy * dy)
      if len > 1e-6 then return dx / len, dy / len end
    end
  end
  return 0, 0
end

-- Position actuelle (pixels de la carte) ; pos(id) : position d'un temple
function MapWalker:position(pos)
  if self.at then return pos(self.at) end
  local pts, cum = self.pts, self.cum
  for i = 2, #pts do
    if self.s <= cum[i] then
      local seg = cum[i] - cum[i - 1]
      local f = seg > 0 and (self.s - cum[i - 1]) / seg or 0
      return pts[i - 1][1] + (pts[i][1] - pts[i - 1][1]) * f, pts[i - 1][2] + (pts[i][2] - pts[i - 1][2]) * f
    end
  end
  return pts[#pts][1], pts[#pts][2]
end

-- Temple le plus proche (celui où l'on est, sinon le bout du chemin le plus proche)
function MapWalker:nearest()
  if self.at then return self.at end
  return self.s < self.total / 2 and self.a or self.b
end

-- Avance de dt secondes avec la poussée (ix, iy) (longueur ≤ 1) à speed px/s.
-- Retourne le déplacement effectué (dx, dy) et le temple atteint s'il y en a un.
function MapWalker:update(dt, ix, iy, paths, route, speed)
  local mag = math.sqrt(ix * ix + iy * iy)
  if mag < DEAD then return 0, 0, nil end
  if mag > 1 then ix, iy, mag = ix / mag, iy / mag, 1 end
  if self.at then
    local best, best_dot, best_pts
    for _, p in ipairs(paths) do
      local other = (p[1] == self.at and p[2]) or (p[2] == self.at and p[1]) or nil
      if other then
        local pts = route(self.at, other)
        if #pts >= 2 then
          local dx, dy = pts[2][1] - pts[1][1], pts[2][2] - pts[1][2]
          local len = math.sqrt(dx * dx + dy * dy)
          local d = len > 0 and (ix * dx + iy * dy) / (len * mag) or -1
          if d > START_COS and (not best_dot or d > best_dot) then best, best_dot, best_pts = other, d, pts end
        end
      end
    end
    if not best then return 0, 0, nil end
    -- chemins partant de ce temple : candidats pour les fourches
    self.cands = {}
    for _, p in ipairs(paths) do
      local other = (p[1] == self.at and p[2]) or (p[2] == self.at and p[1]) or nil
      if other then self.cands[#self.cands + 1] = { b = other, pts = route(self.at, other) } end
    end
    self.a, self.b, self.pts, self.at = self.at, best, best_pts, nil
    self.cum, self.total = measure(best_pts)
    self.s = 0
  end
  -- Fourche : tant que le chat est sur le tronc commun à plusieurs chemins (mêmes points jusqu'au
  -- prochain point du tracé), il prend la branche dont la portion devant lui est la mieux alignée
  -- avec la poussée (la position ne change pas : même tronc)
  if self.cands and #self.cands > 1 then
    local j = #self.pts
    for i = 1, #self.pts do
      if self.cum[i] >= self.s - 1e-6 then j = i break end
    end
    local function shares(c)
      if #c.pts < j then return false end
      for k = 1, j do
        local p, q = c.pts[k], self.pts[k]
        if math.abs(p[1] - q[1]) > 1e-3 or math.abs(p[2] - q[2]) > 1e-3 then return false end
      end
      return true
    end
    -- juste avant (ou sur) le point de fourche : on juge la portion qui part de ce point
    local at_s = self.s
    if self.cum[j] - self.s <= speed * dt + 1e-6 then at_s = self.cum[j] end
    local best_c, best_d = nil, nil
    for _, c in ipairs(self.cands) do
      if shares(c) then
        local saved_pts, saved_cum = self.pts, self.cum
        self.pts, self.cum = c.pts, measure(c.pts)
        local fx, fy = segment(self, at_s, 1)
        self.pts, self.cum = saved_pts, saved_cum
        local d = ix * fx + iy * fy
        if c.b == self.b then d = d + 0.05 end -- garder la branche actuelle à égalité
        if not best_d or d > best_d then best_c, best_d = c, d end
      end
    end
    if best_c and best_c.b ~= self.b then
      self.b, self.pts = best_c.b, best_c.pts
      self.cum, self.total = measure(best_c.pts)
    end
  end
  -- en avant (portion qui part d'ici) ou en arrière (portion qui arrive ici) : la mieux alignée
  local fx, fy = segment(self, self.s, 1)
  local bx, by = segment(self, self.s, -1)
  local fwd = ix * fx + iy * fy
  local back = -(ix * bx + iy * by)
  local along = (fwd >= back) and math.max(0, fwd) or -math.max(0, back)
  local x0, y0 = self:position()
  self.s = self.s + along * speed * dt
  local arrived = nil
  if self.s >= self.total then self.s, arrived = self.total, self.b
  elseif self.s <= 0 then self.s, arrived = 0, self.a end
  local x1, y1 = self:position()
  if arrived then
    self.at, self.a, self.b, self.pts, self.cands = arrived, nil, nil, nil, nil
  end
  return x1 - x0, y1 - y0, arrived
end

return MapWalker
