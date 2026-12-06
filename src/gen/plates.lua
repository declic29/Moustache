-- src/gen/plates.lua — Dalles de pression surprise (Mission 06, décisions du 03/12/2026). Lua pur.
-- Deux sortes, en plus des dalles qui baissent une herse de pics (verrou « plate », src/gen/locks.lua) :
--   « secret » : dans la salle voisine d'une salle secrète, la dalle ouvre le mur fissuré.
--   « trap »   : piège qui se referme. La dalle est sur la première case d'une salle, à l'entrée d'un
--                couloir ; marcher dessus lève des pics dans ce couloir, juste derrière le joueur.
--                Seuls des couloirs de boucle (hors arbre couvrant, sans verrou) sont choisis : leur
--                fermeture laisse toujours toutes les salles reliées (vérifié aussi par le validateur).
local grid = require("src.gen.grid")
local layout = require("src.gen.layout")

local plates = {}

local function main_rooms_connected(L, removed)
  local adj = layout.adjacency(L.rooms, L.edges, function(e) return not removed[e.id] end)
  local dist = layout.graph_bfs(adj, L.entrance.room)
  for i, room in ipairs(L.rooms) do
    if not layout.is_hidden_room(room) and dist[i] == nil then return false end
  end
  return true
end

-- Avant la rasterisation : couloirs des pièges qui se referment (réduits à une voie)
function plates.choose_closing_edges(r, L, count)
  L.closing = {}
  if count <= 0 then return end
  local candidates = {}
  for _, e in ipairs(L.edges) do
    if not e.tree and e.lock == 0 then candidates[#candidates + 1] = e end
  end
  r:shuffle(candidates)
  local removed = {}
  for _, e in ipairs(candidates) do
    if #L.closing >= count then break end
    removed[e.id] = true
    if main_rooms_connected(L, removed) then
      e.closing = true
      e.width = 1
      -- Salle où se trouve la dalle : de préférence pas l'entrée
      local ends = { e.a, e.b }
      r:shuffle(ends)
      if ends[1] == L.entrance.room then ends[1], ends[2] = ends[2], ends[1] end
      e.closing_rooms = ends
      L.closing[#L.closing + 1] = e
    else
      removed[e.id] = nil
    end
  end
end

-- Nombre de chemins (couloirs, entrée, sorties) passant par chaque case
local function shared_counts(L)
  local shared = {}
  local function count(list)
    for _, t in ipairs(list) do
      local i = t[2] * L.size + t[1] + 1
      shared[i] = (shared[i] or 0) + 1
    end
  end
  for _, e in ipairs(L.edges) do count(e.tiles) end
  count(L.entrance.tiles)
  for _, ex in ipairs(L.exits) do count(ex.tiles) end
  return shared
end

-- Case de pics (première case du couloir hors de la salle) et case de la dalle (juste avant, dans la salle)
local function trap_tiles(L, e, room_id, shared, occupied)
  local room = L.rooms[room_id]
  local tiles, n = e.tiles, #e.tiles
  local from_end = (e.b == room_id)
  local prev
  for k = 1, n do
    local t = from_end and tiles[n - k + 1] or tiles[k]
    if not grid.rect_contains(room, t[1], t[2]) then
      if not prev then return nil end
      local si = t[2] * L.size + t[1] + 1
      local pi = prev[2] * L.size + prev[1] + 1
      if shared[si] == 1 and L.tiles[si] == grid.FLOOR and L.tiles[pi] == grid.FLOOR and not occupied[pi] then
        return t, prev
      end
      return nil
    end
    prev = t
  end
  return nil
end

-- Après la rasterisation, avant le peuplement
function plates.place(r, L, cfg)
  L.plates = {}
  local size = L.size
  local occupied = {}
  local function key(x, y) return y * size + x + 1 end
  local function take(x, y) occupied[key(x, y)] = true end
  take(L.treasure.tx, L.treasure.ty)
  for _, lk in ipairs(L.locks) do take(lk.tx, lk.ty) end
  for _, d in ipairs(L.doors) do take(d.tx, d.ty) end
  for _, t in ipairs(require("src.gen.chasms").tiles(L)) do take(t[1], t[2]) end -- gouffres et bouts des ponts
  for _, t in ipairs(require("src.gen.rivers").tiles(L)) do take(t[1], t[2]) end -- rivières et berges

  -- Pièges qui se referment
  local shared = shared_counts(L)
  for _, e in ipairs(L.closing or {}) do
    for _, room_id in ipairs(e.closing_rooms) do
      local spike, plate = trap_tiles(L, e, room_id, shared, occupied)
      if spike then
        take(plate[1], plate[2]); take(spike[1], spike[2])
        L.plates[#L.plates + 1] = { kind = "trap", tx = plate[1], ty = plate[2], edge = e.id,
                                    spikes = { { spike[1], spike[2] } } }
        break
      end
    end
  end

  -- Dalles des salles au trésor : dans la salle voisine (hôte), case intérieure libre
  for i, v in ipairs(L.vaults or {}) do
    local host = L.rooms[v.host]
    local list = {}
    for y = host.y + 1, host.y + host.h - 2 do
      for x = host.x + 1, host.x + host.w - 2 do
        if not occupied[key(x, y)] and L.tiles[key(x, y)] == grid.FLOOR then list[#list + 1] = { x, y } end
      end
    end
    if #list == 0 then return nil, "dalle de salle au trésor impossible" end
    local t = r:pick(list)
    take(t[1], t[2])
    L.plates[#L.plates + 1] = { kind = "vault", tx = t[1], ty = t[2], vault = i }
  end

  -- Dalles qui ouvrent un passage secret : dans la salle hôte, case intérieure libre
  for i, s in ipairs(L.secrets or {}) do
    if r:chance_permille(cfg.secret_plate_permille or 0) then
      local host = L.rooms[s.host]
      local list = {}
      for y = host.y + 1, host.y + host.h - 2 do
        for x = host.x + 1, host.x + host.w - 2 do
          if not occupied[key(x, y)] and L.tiles[key(x, y)] == grid.FLOOR then list[#list + 1] = { x, y } end
        end
      end
      if #list > 0 then
        local t = r:pick(list)
        take(t[1], t[2])
        L.plates[#L.plates + 1] = { kind = "secret", tx = t[1], ty = t[2], secret = i }
      end
    end
  end
  return true
end

-- Cases de pics de tous les pièges qui se referment (validateur, plan d'effondrement)
function plates.closing_tiles(T)
  local list = {}
  for _, pl in ipairs(T.plates or {}) do
    if pl.kind == "trap" then
      for _, t in ipairs(pl.spikes) do list[#list + 1] = t end
    end
  end
  return list
end

return plates
