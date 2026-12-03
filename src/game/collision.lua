-- src/game/collision.lua — Collisions d'une boîte (AABB) contre une grille de tuiles (Lua pur).
-- La boîte est décrite par son centre (x, y) et ses demi-dimensions (hw, hh).
-- Déplacement axe par axe, découpé en sous-pas pour éviter de traverser un mur à grande vitesse.
local collision = {}

local EPS = 1e-6
local MAX_SUBSTEP = 4 -- px : bien inférieur à une tuile

local floor = math.floor

-- Vrai si la boîte touche une tuile solide.
function collision.box_blocked(map, x, y, hw, hh)
  local ts = map.tile_size
  local tx0 = floor((x - hw) / ts)
  local tx1 = floor((x + hw - EPS) / ts)
  local ty0 = floor((y - hh) / ts)
  local ty1 = floor((y + hh - EPS) / ts)
  for ty = ty0, ty1 do
    for tx = tx0, tx1 do
      if map:is_solid(tx, ty) then
        return true
      end
    end
  end
  return false
end

-- Déplace la boîte sur X d'une distance dx ; retourne le nouveau x et vrai si bloquée.
local function move_x_once(map, x, y, hw, hh, dx)
  local ts = map.tile_size
  local nx = x + dx
  local ty0 = floor((y - hh) / ts)
  local ty1 = floor((y + hh - EPS) / ts)
  if dx > 0 then
    local col = floor((nx + hw - EPS) / ts)
    for ty = ty0, ty1 do
      if map:is_solid(col, ty) then
        return col * ts - hw, true
      end
    end
  elseif dx < 0 then
    local col = floor((nx - hw) / ts)
    for ty = ty0, ty1 do
      if map:is_solid(col, ty) then
        return (col + 1) * ts + hw, true
      end
    end
  end
  return nx, false
end

local function move_y_once(map, x, y, hw, hh, dy)
  local ts = map.tile_size
  local ny = y + dy
  local tx0 = floor((x - hw) / ts)
  local tx1 = floor((x + hw - EPS) / ts)
  if dy > 0 then
    local row = floor((ny + hh - EPS) / ts)
    for tx = tx0, tx1 do
      if map:is_solid(tx, row) then
        return row * ts - hh, true
      end
    end
  elseif dy < 0 then
    local row = floor((ny - hh) / ts)
    for tx = tx0, tx1 do
      if map:is_solid(tx, row) then
        return (row + 1) * ts + hh, true
      end
    end
  end
  return ny, false
end

-- Déplace sur X puis sur Y, par sous-pas. Retourne x, y, bloqué_x, bloqué_y.
function collision.move(map, x, y, hw, hh, dx, dy)
  local blocked_x, blocked_y = false, false
  local hit

  local remaining = dx
  while remaining ~= 0 do
    local step = math.max(-MAX_SUBSTEP, math.min(MAX_SUBSTEP, remaining))
    remaining = remaining - step
    x, hit = move_x_once(map, x, y, hw, hh, step)
    if hit then blocked_x = true; break end
  end

  remaining = dy
  while remaining ~= 0 do
    local step = math.max(-MAX_SUBSTEP, math.min(MAX_SUBSTEP, remaining))
    remaining = remaining - step
    y, hit = move_y_once(map, x, y, hw, hh, step)
    if hit then blocked_y = true; break end
  end

  return x, y, blocked_x, blocked_y
end

-- Glissement d'angle : la boîte est bloquée en avançant sur un axe (dir = ±1 sur « axis »).
-- Cherche le plus petit décalage sur l'autre axe (≤ tolerance) qui libère le passage.
-- Retourne le décalage signé (0 si aucun).
function collision.corner_offset(map, x, y, hw, hh, axis, dir, tolerance)
  for k = 1, tolerance do
    for s = -1, 1, 2 do
      local o = k * s
      local tx, ty = x, y
      if axis == "x" then ty = y + o else tx = x + o end
      -- Le décalage lui-même doit être libre, puis l'avancée d'1 px dans la direction voulue
      if not collision.box_blocked(map, tx, ty, hw, hh) then
        local ax, ay = tx, ty
        if axis == "x" then ax = tx + dir else ay = ty + dir end
        if not collision.box_blocked(map, ax, ay, hw, hh) then
          return o
        end
      end
    end
  end
  return 0
end

return collision
