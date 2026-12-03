-- src/gen/rasterize.lua — Conversion du squelette en grille de tuiles (Lua pur).
local grid = require("src.gen.grid")
local locks = require("src.gen.locks")

local rasterize = {}

-- Cases occupées par les couloirs (pour que les salles secrètes les évitent)
function rasterize.corridor_mask(L)
  local size = L.size
  local mask = {}
  local function mark(t) mask[t[2] * size + t[1] + 1] = true end
  for _, e in ipairs(L.edges) do
    for _, t in ipairs(e.tiles) do mark(t) end
  end
  for _, t in ipairs(L.entrance.tiles) do mark(t) end
  for _, ex in ipairs(L.exits) do
    for _, t in ipairs(ex.tiles) do mark(t) end
  end
  return mask
end

function rasterize.build(L)
  local size = L.size
  local tiles = grid.new(size, size, grid.WALL)
  local function set(x, y, v)
    if grid.in_bounds(size, size, x, y) then tiles[y * size + x + 1] = v end
  end
  local function get(x, y)
    if not grid.in_bounds(size, size, x, y) then return grid.WALL end
    return tiles[y * size + x + 1]
  end

  -- Salles
  for _, room in ipairs(L.rooms) do
    for y = room.y, room.y + room.h - 1 do
      for x = room.x, room.x + room.w - 1 do set(x, y, grid.FLOOR) end
    end
  end

  -- Couloirs (deuxième voie décalée pour les couloirs larges, sans percer le bord de la carte)
  for _, e in ipairs(L.edges) do
    for k, t in ipairs(e.tiles) do
      set(t[1], t[2], grid.FLOOR)
      if e.width == 2 then
        local nx, ny = t[1], t[2]
        local prev, nxt = e.tiles[k - 1], e.tiles[k + 1]
        local ref = nxt or prev
        if ref and ref[2] == t[2] then ny = ny + 1 else nx = nx + 1 end
        if nx > 0 and ny > 0 and nx < size - 1 and ny < size - 1 then set(nx, ny, grid.FLOOR) end
      end
    end
  end

  -- Entrée et sorties : couloir droit jusqu'au bord ; la case du bord porte le code
  for _, t in ipairs(L.entrance.tiles) do set(t[1], t[2], grid.FLOOR) end
  local et = L.entrance.tiles[#L.entrance.tiles]
  set(et[1], et[2], grid.ENTRANCE)
  L.entrance.tx, L.entrance.ty = et[1], et[2]
  for _, ex in ipairs(L.exits) do
    for _, t in ipairs(ex.tiles) do set(t[1], t[2], grid.FLOOR) end
    local last = ex.tiles[#ex.tiles]
    set(last[1], last[2], grid.EXIT)
    ex.tx, ex.ty = last[1], last[2]
  end

  -- Portes verrouillées
  -- Portes verrouillées ; herse de pics pour les verrous à dalle
  local lock_kind = {}
  for _, lk in ipairs(L.locks) do lock_kind[lk.id] = lk.kind end
  L.doors = {}
  for _, e in ipairs(L.edges) do
    if e.lock > 0 then
      local dx, dy = locks.door_tile(L, e)
      if not dx then return nil, "porte impossible" end
      local spikes = lock_kind[e.lock] == "plate"
      set(dx, dy, spikes and grid.SPIKES or grid.DOOR)
      L.doors[#L.doors + 1] = { lock = e.lock, edge = e.id, tx = dx, ty = dy, kind = spikes and "spikes" or "door" }
    end
  end

  -- Murs secrets
  for _, s in ipairs(L.secrets or {}) do
    set(s.wall[1], s.wall[2], grid.SECRET)
  end

  -- Artefact : centre de la salle du trésor
  local tr = L.rooms[L.treasure_room]
  L.treasure = { tx = tr.x + math.floor(tr.w / 2), ty = tr.y + math.floor(tr.h / 2) }

  L.tiles = tiles
  L.get = get
  return tiles
end

return rasterize
