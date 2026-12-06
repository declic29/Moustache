-- src/gen/locks.lua — Verrous (portes) et clés/leviers, sans blocage possible (GAME_RULES.md §2.3, V3).
-- Principe : on choisit des couloirs de l'arbre couvrant sur le chemin entrée → trésor.
-- Couper l'arbre au couloir i sépare les salles en S_i (côté entrée) et le reste.
-- Toutes les arêtes qui franchissent cette coupure reçoivent le verrou i (le plus élevé si plusieurs),
-- et la clé/le levier i est placé dans S_i, accessible avec les verrous 1..i-1 ouverts.
local grid = require("src.gen.grid")
local layout = require("src.gen.layout")

local locks = {}

-- Salles du côté de « start » quand l'arête « cut » est retirée de l'arbre
local function side_of_cut(rooms, edges, start, cut)
  local adj = layout.adjacency(rooms, edges, function(e) return e.tree and e ~= cut end)
  local dist = layout.graph_bfs(adj, start)
  local side = {}
  for i = 1, #rooms do side[i] = dist[i] ~= nil end
  return side
end

function locks.place(r, L, count, kinds)
  kinds = kinds or { "key", "lever" }
  L.locks = {}
  if count <= 0 then return true end
  local rooms, edges = L.rooms, L.edges
  local start, goal = L.entrance.room, L.treasure_room

  -- Chemin dans l'arbre de l'entrée au trésor
  local tree_adj = layout.adjacency(rooms, edges, function(e) return e.tree end)
  local _, via = layout.graph_bfs(tree_adj, start)
  local path = {}
  local cur = goal
  while cur ~= start do
    local e = via[cur]
    table.insert(path, 1, e)
    cur = (e.a == cur) and e.b or e.a
  end
  if #path < count then
    count = #path
  end
  if count == 0 then return true end

  -- Couloirs verrouillés répartis le long du chemin (le dernier juste avant le trésor)
  local chosen = {}
  for i = 1, count do
    local index = math.floor(i * #path / count)
    if index < 1 then index = 1 end
    chosen[#chosen + 1] = path[index]
  end

  local previous_side = nil
  for i, cut in ipairs(chosen) do
    local side
    if i == count then
      -- 06/12/2026 : la dernière porte ferme la salle de l'idole et elle seule : toutes les arêtes de
      -- cette salle (aucune porte ailleurs, jamais de porte « décorative »). Clé : dans une salle
      -- atteignable sans passer par la salle de l'idole.
      local adj = layout.adjacency(rooms, edges, function(e) return e.a ~= goal and e.b ~= goal end)
      local dist = layout.graph_bfs(adj, start)
      side = {}
      for k = 1, #rooms do side[k] = dist[k] ~= nil and k ~= goal end
      for _, e in ipairs(edges) do
        if e.a == goal or e.b == goal then
          e.lock = i
          e.width = 1
          e.outer = goal
        end
      end
    else
      side = side_of_cut(rooms, edges, start, cut)
      -- Verrou sur toutes les arêtes qui franchissent la coupure
      for _, e in ipairs(edges) do
        if side[e.a] ~= side[e.b] then
          e.lock = i
          e.width = 1 -- une porte occupe une case : couloir étroit
          e.outer = side[e.a] and e.b or e.a -- salle située au-delà de la porte
        end
      end
    end
    -- Salles où placer la clé/le levier : S_i sans S_(i-1) (zone nouvellement accessible)
    local candidates = {}
    for k = 1, #rooms do
      if side[k] and rooms[k].role ~= "secret" and rooms[k].role ~= "vault" and (not previous_side or not previous_side[k]) then
        candidates[#candidates + 1] = k
      end
    end
    if #candidates == 0 then
      for k = 1, #rooms do
        if side[k] and rooms[k].role ~= "secret" and rooms[k].role ~= "vault" then candidates[#candidates + 1] = k end
      end
    end
    -- Éviter l'entrée si possible (la première clé ne doit pas être sous les pieds du joueur)
    if #candidates > 1 then
      for k = #candidates, 1, -1 do
        if candidates[k] == start then table.remove(candidates, k) end
      end
    end
    local room_id = r:pick(candidates)
    local room = rooms[room_id]
    local kind = r:pick(kinds)
    -- 06/12/2026 : la dernière porte (celle de la salle de l'idole) s'ouvre toujours avec la clé
    -- ancienne, cachée dans un coffre
    if i == count then kind = "key" end
    local tx, ty
    if kind == "lever" then
      -- levier contre le mur du haut de la salle
      tx, ty = room.x + r:int(0, room.w - 1), room.y
    else -- clé ou dalle de pression : à l'intérieur de la salle
      tx, ty = room.x + r:int(1, room.w - 2), room.y + r:int(1, room.h - 2)
    end
    L.locks[#L.locks + 1] = { id = i, kind = kind, room = room_id, tx = tx, ty = ty }
    previous_side = side
  end
  return true
end

-- Portes de sortie (06/12/2026, demande du développeur) : chaque sortie est fermée par une porte que
-- seule la « clé des sorties » ouvre (une seule clé pour toutes les sorties), cachée dans un coffre
-- d'une salle ordinaire (ni l'entrée, ni la salle de l'idole, ni une salle cachée). L'entrée reste
-- ouverte. Appelé après la rasterisation, les gouffres et les rivières (cases libres connues).
-- busy : liste de cases {x, y} à éviter (gouffres, rivières et leurs berges).
function locks.place_exit_key(r, L, busy)
  if #L.exits == 0 then return true end
  local size = L.size
  local function key(x, y) return y * size + x + 1 end
  local taken = {}
  for _, t in ipairs(busy or {}) do taken[key(t[1], t[2])] = true end
  taken[key(L.treasure.tx, L.treasure.ty)] = true
  for _, lk in ipairs(L.locks) do taken[key(lk.tx, lk.ty)] = true end
  local candidates = {}
  for id, room in ipairs(L.rooms) do
    if (room.role == "normal" or room.role == "exit") and id ~= L.treasure_room and room.w >= 3 and room.h >= 3 then
      candidates[#candidates + 1] = id
    end
  end
  if #candidates == 0 then
    for id, room in ipairs(L.rooms) do
      if room.role == "entrance" and room.w >= 3 and room.h >= 3 then candidates[#candidates + 1] = id end
    end
  end
  local spot, room_id
  while #candidates > 0 and not spot do
    local k = r:int(1, #candidates)
    local id = table.remove(candidates, k)
    local room = L.rooms[id]
    local tiles = {}
    for y = room.y + 1, room.y + room.h - 2 do
      for x = room.x + 1, room.x + room.w - 2 do
        if L.tiles[key(x, y)] == grid.FLOOR and not taken[key(x, y)] then tiles[#tiles + 1] = { x, y } end
      end
    end
    if #tiles > 0 then spot, room_id = r:pick(tiles), id end
  end
  if not spot then return nil, "clé des sorties impossible à placer" end
  local id = #L.locks + 1
  L.locks[#L.locks + 1] = { id = id, kind = "key", exit = true, room = room_id, tx = spot[1], ty = spot[2] }
  for i, ex in ipairs(L.exits) do
    local t = ex.tiles[#ex.tiles - 1] -- case du couloir juste avant le bord (la sortie elle-même reste)
    if not t then return nil, "sortie trop courte pour une porte" end
    L.tiles[key(t[1], t[2])] = grid.DOOR
    L.doors[#L.doors + 1] = { lock = id, tx = t[1], ty = t[2], kind = "exit", exit = i }
    ex.door = { tx = t[1], ty = t[2] }
  end
  return true
end

-- Case de porte d'une arête verrouillée : première case du couloir hors de la salle « outer »,
-- en partant de cette salle.
function locks.door_tile(L, e)
  local outer = L.rooms[e.outer]
  local tiles = e.tiles
  local from_end = (e.b == e.outer) -- le couloir est orienté de a vers b
  local n = #tiles
  for k = 1, n do
    local t = from_end and tiles[n - k + 1] or tiles[k]
    if not grid.rect_contains(outer, t[1], t[2]) then
      return t[1], t[2]
    end
  end
  return nil
end

return locks
