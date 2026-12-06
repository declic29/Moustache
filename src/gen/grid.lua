-- src/gen/grid.lua — Outils de grille pour la génération (Lua pur).
-- Grille plate : index = y * w + x + 1, coordonnées de case à partir de 0.
local grid = {}

-- Codes de tuiles (partagés avec src/game/grid_map.lua)
grid.FLOOR = 0
grid.WALL = 1
grid.DOOR = 2      -- porte verrouillée (levier ou clé ancienne)
grid.SECRET = 3    -- mur secret (passage dissimulé)
grid.EXIT = 4      -- sortie (bord de carte)
grid.ENTRANCE = 5  -- entrée (bord de carte)
-- 6 est réservé à l'état de jeu (porte ouverte, src/game/grid_map.lua)
grid.SPIKES = 7    -- herse de pics levée (verrou « plate » : baissée par une dalle de pression)
-- 8 à 10 sont réservés à l'état de jeu (pics baissés, sol effondré, éboulement)
grid.CHASM = 11    -- gouffre (vide) : infranchissable, mais on voit par-dessus
grid.BRIDGE = 12   -- pont de corde au-dessus d'un gouffre : franchissable
grid.WATER = 13    -- eau d'une rivière : se traverse à gué, plus lentement (piranhas)

function grid.new(w, h, value)
  local t = {}
  for i = 1, w * h do t[i] = value end
  return t
end

function grid.index(w, x, y)
  return y * w + x + 1
end

function grid.in_bounds(w, h, x, y)
  return x >= 0 and y >= 0 and x < w and y < h
end

local DX = { 1, -1, 0, 0 }
local DY = { 0, 0, 1, -1 }
grid.DX, grid.DY = DX, DY

-- Parcours en largeur. passable(code, index) → bool. starts : liste d'indices.
-- Retourne un tableau dist (indice → distance en cases, absent si non atteint).
function grid.bfs(tiles, w, h, starts, passable)
  local dist = {}
  local queue, head = {}, 1
  for i = 1, #starts do
    local s = starts[i]
    if dist[s] == nil then
      dist[s] = 0
      queue[#queue + 1] = s
    end
  end
  while head <= #queue do
    local cur = queue[head]
    head = head + 1
    local cx = (cur - 1) % w
    local cy = (cur - 1 - cx) / w
    local d = dist[cur] + 1
    for k = 1, 4 do
      local nx, ny = cx + DX[k], cy + DY[k]
      if nx >= 0 and ny >= 0 and nx < w and ny < h then
        local ni = ny * w + nx + 1
        if dist[ni] == nil and passable(tiles[ni], ni) then
          dist[ni] = d
          queue[#queue + 1] = ni
        end
      end
    end
  end
  return dist
end

function grid.rect_contains(r, x, y)
  return x >= r.x and y >= r.y and x < r.x + r.w and y < r.y + r.h
end

-- Vrai si deux rectangles, l'un agrandi de « margin », se chevauchent.
function grid.rects_overlap(a, b, margin)
  return a.x - margin < b.x + b.w and b.x < a.x + a.w + margin
     and a.y - margin < b.y + b.h and b.y < a.y + a.h + margin
end

function grid.center(r)
  return r.x + math.floor(r.w / 2), r.y + math.floor(r.h / 2)
end

return grid
