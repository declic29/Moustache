-- src/gen/chasms.lua — Gouffres franchis par un pont de corde (06/12/2026, demande du développeur).
-- Un gouffre est une bande de 2 cases de haut qui traverse toute la largeur d'une salle ;
-- un pont de 2 cases de large le franchit (le chat passe dessus, le pont tangue : rendu seul).
-- La salle reste d'un seul tenant par le pont, donc rien ne change pour l'accessibilité :
-- le validateur le vérifie de toute façon (le pont est franchissable, le vide ne l'est pas).
-- Lua pur, appelé après la rasterisation et avant les dalles et le peuplement.
local grid = require("src.gen.grid")

local chasms = {}

local BAND_H, BRIDGE_W = 2, 2
local MIN_W, MIN_H = 6, 5   -- 2 cases de vide de chaque côté du pont, au moins 1 rangée de sol au-dessus et au-dessous

function chasms.place(r, L, count)
  L.chasms = {}
  if not count or count <= 0 then return true end
  local size, tiles = L.size, L.tiles
  local function at(x, y)
    if not grid.in_bounds(size, size, x, y) then return grid.WALL end
    return tiles[y * size + x + 1]
  end
  local reserved = {}
  local function key(x, y) return y * size + x + 1 end
  reserved[key(L.treasure.tx, L.treasure.ty)] = true
  for _, lk in ipairs(L.locks) do reserved[key(lk.tx, lk.ty)] = true end
  -- murs des salles secrètes et des salles au trésor : le gouffre ne doit jamais passer devant
  -- (06/12/2026 : une salle au trésor s'ouvrait sur le vide et restait inaccessible)
  local hidden = {}
  for _, list in ipairs({ L.secrets or {}, L.vaults or {} }) do
    for _, s in ipairs(list) do hidden[key(s.wall[1], s.wall[2])] = true end
  end

  -- Rangées possibles d'une salle : bande sans ouverture sur les côtés, ni case réservée.
  -- 2 rangées de sol de chaque côté si la salle est assez haute, sinon 1.
  local function bands(room)
    local list = {}
    local m = room.h >= BAND_H + 4 and 2 or 1
    for cy = room.y + m, room.y + room.h - m - BAND_H do
      local ok = true
      for y = cy, cy + BAND_H - 1 do
        if at(room.x - 1, y) ~= grid.WALL or at(room.x + room.w, y) ~= grid.WALL then ok = false end
        if hidden[key(room.x - 1, y)] or hidden[key(room.x + room.w, y)] then ok = false end
        for x = room.x, room.x + room.w - 1 do
          if at(x, y) ~= grid.FLOOR or reserved[key(x, y)] then ok = false end
        end
      end
      if ok then list[#list + 1] = cy end
    end
    return list
  end

  local hosts = {}
  for i, room in ipairs(L.rooms) do
    if (room.role == "normal" or room.role == "exit") and room.w >= MIN_W and room.h >= MIN_H
       and #bands(room) > 0 then
      hosts[#hosts + 1] = i
    end
  end

  for _ = 1, count do
    if #hosts == 0 then break end
    local k = r:int(1, #hosts)
    local id = table.remove(hosts, k)
    local room = L.rooms[id]
    local cy = r:pick(bands(room))
    -- pont plutôt vers le milieu de la salle (au moins 2 cases de vide de chaque côté)
    local lo, hi = room.x + 2, room.x + room.w - 2 - BRIDGE_W
    local mid = room.x + math.floor((room.w - BRIDGE_W) / 2)
    local bx = math.max(lo, math.min(hi, mid + r:int(-1, 1)))
    for y = cy, cy + BAND_H - 1 do
      for x = room.x, room.x + room.w - 1 do
        local on_bridge = x >= bx and x < bx + BRIDGE_W
        tiles[y * size + x + 1] = on_bridge and grid.BRIDGE or grid.CHASM
      end
    end
    L.chasms[#L.chasms + 1] = { room = id, x = room.x, y = cy, w = room.w, h = BAND_H,
                                bridge = { tx = bx, ty = cy, w = BRIDGE_W, h = BAND_H } }
  end
  return true
end

-- Cases à laisser libres : le gouffre (vide et pont) et les deux bouts du pont, où débordent
-- ses poteaux (dalles, pièces, pièges… n'y sont jamais posés)
function chasms.tiles(L)
  local list = {}
  for _, c in ipairs(L.chasms or {}) do
    for y = c.y, c.y + c.h - 1 do
      for x = c.x, c.x + c.w - 1 do list[#list + 1] = { x, y } end
    end
    local b = c.bridge
    for x = b.tx - 1, b.tx + b.w do -- les poteaux débordent d'une demi-case de chaque côté
      list[#list + 1] = { x, b.ty - 1 }
      list[#list + 1] = { x, b.ty + b.h }
    end
  end
  return list
end

return chasms
