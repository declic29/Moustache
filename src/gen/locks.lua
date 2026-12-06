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
    local side = side_of_cut(rooms, edges, start, cut)
    -- Verrou sur toutes les arêtes qui franchissent la coupure
    for _, e in ipairs(edges) do
      if side[e.a] ~= side[e.b] then
        e.lock = i
        e.width = 1 -- une porte occupe une case : couloir étroit
        e.outer = side[e.a] and e.b or e.a -- salle située au-delà de la porte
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
