-- src/gen/layout.lua — Squelette du temple : salles, graphe (arbre couvrant + boucles), couloirs,
-- entrée, salle du trésor, sorties, salles secrètes. Lua pur, déterministe (GAME_RULES.md §2.3).
-- Résultat purement géométrique : la rasterisation en tuiles est faite par rasterize.lua.
local grid = require("src.gen.grid")

local layout = {}

local abs, floor = math.abs, math.floor

-- Salles ------------------------------------------------------------------

local function place_rooms(r, size, p, margin)
  local rooms = {}
  local target = r:int(p.rooms[1], p.rooms[2])
  local tries = target * 30
  while #rooms < target and tries > 0 do
    tries = tries - 1
    local w = r:int(p.room_size[1], p.room_size[2])
    local h = r:int(p.room_size[1], p.room_size[2])
    -- 2 cases de bord : le mur extérieur + une rangée pour les couloirs de sortie
    local room = { x = r:int(2, size - w - 2), y = r:int(2, size - h - 2), w = w, h = h }
    local ok = true
    for i = 1, #rooms do
      if grid.rects_overlap(room, rooms[i], margin) then ok = false; break end
    end
    if ok then
      room.id = #rooms + 1
      room.role = "normal"
      rooms[#rooms + 1] = room
    end
  end
  return rooms
end

-- Couloirs ----------------------------------------------------------------

-- Liste des cases d'un couloir en L de (x1,y1) à (x2,y2). horizontal_first : sens du coude.
local function l_path(x1, y1, x2, y2, horizontal_first)
  local tiles = {}
  local function add(x, y) tiles[#tiles + 1] = { x, y } end
  local sx = x2 >= x1 and 1 or -1
  local sy = y2 >= y1 and 1 or -1
  if horizontal_first then
    for x = x1, x2, sx do add(x, y1) end
    for y = y1 + sy, y2, sy do add(x2, y) end
  else
    for y = y1, y2, sy do add(x1, y) end
    for x = x1 + sx, x2, sx do add(x, y2) end
  end
  return tiles
end

-- Un couloir ne doit traverser aucune autre salle (agrandie d'une case pour garder des murs).
local function path_is_clear(tiles, rooms, a, b, size)
  for i = 1, #tiles do
    local x, y = tiles[i][1], tiles[i][2]
    if x < 1 or y < 1 or x > size - 2 or y > size - 2 then return false end
    if not grid.rect_contains(a, x, y) and not grid.rect_contains(b, x, y) then
      for k = 1, #rooms do
        local room = rooms[k]
        if room ~= a and room ~= b then
          local grown = { x = room.x - 1, y = room.y - 1, w = room.w + 2, h = room.h + 2 }
          if grid.rect_contains(grown, x, y) then return false end
        end
      end
    end
  end
  return true
end

local function make_corridor(r, rooms, a, b, size)
  local ax, ay = grid.center(a)
  local bx, by = grid.center(b)
  local first = r:int(0, 1) == 1
  for attempt = 1, 2 do
    local hf = (attempt == 1) == first
    local tiles = l_path(ax, ay, bx, by, hf)
    if path_is_clear(tiles, rooms, a, b, size) then
      return tiles, hf
    end
  end
  return nil
end

-- Union-Find pour l'arbre couvrant (Kruskal)
local function uf_new(n)
  local parent = {}
  for i = 1, n do parent[i] = i end
  return parent
end
local function uf_find(parent, i)
  while parent[i] ~= i do
    parent[i] = parent[parent[i]]
    i = parent[i]
  end
  return i
end

local function build_graph(r, rooms, size, p, cfg)
  -- Toutes les paires candidates, triées par distance puis par indices (ordre total, déterministe)
  local candidates = {}
  for i = 1, #rooms do
    for j = i + 1, #rooms do
      local ax, ay = grid.center(rooms[i])
      local bx, by = grid.center(rooms[j])
      candidates[#candidates + 1] = { a = i, b = j, dist = abs(ax - bx) + abs(ay - by) }
    end
  end
  table.sort(candidates, function(u, v)
    if u.dist ~= v.dist then return u.dist < v.dist end
    if u.a ~= v.a then return u.a < v.a end
    return u.b < v.b
  end)

  local edges = {}
  local parent = uf_new(#rooms)
  local unused = {}
  for _, c in ipairs(candidates) do
    local ra, rb = uf_find(parent, c.a), uf_find(parent, c.b)
    local added = false
    if ra ~= rb then
      local tiles = make_corridor(r, rooms, rooms[c.a], rooms[c.b], size)
      if tiles then
        parent[ra] = rb
        edges[#edges + 1] = { a = c.a, b = c.b, tree = true, tiles = tiles, dist = c.dist }
        added = true
      end
    end
    if not added then unused[#unused + 1] = c end
  end

  -- Connexité : toutes les salles doivent être dans le même arbre
  local root = uf_find(parent, 1)
  for i = 2, #rooms do
    if uf_find(parent, i) ~= root then return nil end
  end

  -- Boucles : quelques couloirs supplémentaires parmi les paires proches
  local loops = floor(#rooms * cfg.loop_permille / 1000)
  local shortlist = {}
  for i = 1, math.min(#unused, #rooms * 2) do shortlist[i] = unused[i] end
  r:shuffle(shortlist)
  for _, c in ipairs(shortlist) do
    if loops <= 0 then break end
    local tiles = make_corridor(r, rooms, rooms[c.a], rooms[c.b], size)
    if tiles then
      edges[#edges + 1] = { a = c.a, b = c.b, tree = false, tiles = tiles, dist = c.dist }
      loops = loops - 1
    end
  end

  for i, e in ipairs(edges) do
    e.id = i
    e.width = r:chance_permille(cfg.wide_corridor_permille) and 2 or 1
    e.lock = 0
  end
  return edges
end

-- Graphe ------------------------------------------------------------------

local function adjacency(rooms, edges, filter)
  local adj = {}
  for i = 1, #rooms do adj[i] = {} end
  for _, e in ipairs(edges) do
    if not filter or filter(e) then
      adj[e.a][#adj[e.a] + 1] = { to = e.b, edge = e }
      adj[e.b][#adj[e.b] + 1] = { to = e.a, edge = e }
    end
  end
  return adj
end
layout.adjacency = adjacency

-- Distances en nombre de couloirs depuis une salle ; parent[i] = arête empruntée (arbre BFS)
local function graph_bfs(adj, start)
  local dist, via = { [start] = 0 }, {}
  local queue, head = { start }, 1
  while head <= #queue do
    local cur = queue[head]; head = head + 1
    for _, link in ipairs(adj[cur]) do
      if dist[link.to] == nil then
        dist[link.to] = dist[cur] + 1
        via[link.to] = link.edge
        queue[#queue + 1] = link.to
      end
    end
  end
  return dist, via
end
layout.graph_bfs = graph_bfs

-- Couloir droit d'une salle jusqu'au bord de la carte (entrée / sorties)
local function border_corridor(rooms, room, side, size)
  local cx, cy = grid.center(room)
  local tiles = {}
  local x, y, dx, dy
  if side == "N" then x, y, dx, dy = cx, room.y - 1, 0, -1
  elseif side == "S" then x, y, dx, dy = cx, room.y + room.h, 0, 1
  elseif side == "W" then x, y, dx, dy = room.x - 1, cy, -1, 0
  else x, y, dx, dy = room.x + room.w, cy, 1, 0 end
  while x >= 0 and y >= 0 and x < size and y < size do
    for k = 1, #rooms do
      local other = rooms[k]
      if other ~= room then
        local grown = { x = other.x - 1, y = other.y - 1, w = other.w + 2, h = other.h + 2 }
        if grid.rect_contains(grown, x, y) then return nil end
      end
    end
    tiles[#tiles + 1] = { x, y }
    x, y = x + dx, y + dy
  end
  return tiles -- la dernière case est sur le bord : c'est la sortie
end

local function border_distance(room, size)
  return math.min(room.x, room.y, size - (room.x + room.w), size - (room.y + room.h))
end

local SIDES = { "N", "E", "S", "W" }

-- Choisit un côté libre et retourne le couloir vers le bord le plus court possible
local function best_border_corridor(rooms, room, size, taken)
  local best
  for _, side in ipairs(SIDES) do
    if not taken[side] then
      local tiles = border_corridor(rooms, room, side, size)
      if tiles and (not best or #tiles < #best.tiles) then
        best = { side = side, tiles = tiles }
      end
    end
  end
  return best
end

-- Rôles : entrée, trésor, sorties ------------------------------------------

local function assign_roles(r, rooms, edges, size, p)
  local adj = adjacency(rooms, edges)

  -- Entrée : parmi les 3 salles les plus proches d'un bord
  local order = {}
  for i = 1, #rooms do order[i] = i end
  table.sort(order, function(i, j)
    local di, dj = border_distance(rooms[i], size), border_distance(rooms[j], size)
    if di ~= dj then return di < dj end
    return i < j
  end)
  local entrance_room, entrance_path
  local shortlist = { order[1], order[2], order[3] }
  r:shuffle(shortlist)
  for _, i in ipairs(shortlist) do
    local c = best_border_corridor(rooms, rooms[i], size, {})
    if c then entrance_room, entrance_path = i, c; break end
  end
  if not entrance_room then return nil end
  rooms[entrance_room].role = "entrance"

  -- Trésor : salle la plus éloignée (en couloirs) de l'entrée, puis en distance de Manhattan
  local dist = graph_bfs(adj, entrance_room)
  local ex, ey = grid.center(rooms[entrance_room])
  local treasure, best_d, best_m = nil, -1, -1
  for i = 1, #rooms do
    if i ~= entrance_room then
      local cx, cy = grid.center(rooms[i])
      local m = abs(cx - ex) + abs(cy - ey)
      if dist[i] > best_d or (dist[i] == best_d and m > best_m) then
        treasure, best_d, best_m = i, dist[i], m
      end
    end
  end
  rooms[treasure].role = "treasure"

  -- Sorties : salles éloignées de l'entrée et entre elles, reliées au bord par un couloir droit
  local wanted = r:int(p.exits[1], p.exits[2])
  local exits = {}
  -- Le trésor fait partie des points à fuir : l'évasion doit avoir un vrai trajet
  local chosen = { entrance_room, treasure }
  local tx, ty = grid.center(rooms[treasure])
  local min_from_treasure = math.floor(size / 3)
  local candidates, near = {}, {}
  for i = 1, #rooms do
    if i ~= entrance_room and i ~= treasure then
      local cx, cy = grid.center(rooms[i])
      if abs(cx - tx) + abs(cy - ty) >= min_from_treasure then
        candidates[#candidates + 1] = i
      else
        near[#near + 1] = i
      end
    end
  end
  if #candidates == 0 then candidates = near end -- repli : petit temple
  r:shuffle(candidates)
  while #exits < wanted and #candidates > 0 do
    -- choisit le candidat qui maximise la distance minimale aux salles déjà choisies
    local best_k, best_score = nil, -1
    for k, i in ipairs(candidates) do
      local cx, cy = grid.center(rooms[i])
      local score = math.huge
      for _, j in ipairs(chosen) do
        local jx, jy = grid.center(rooms[j])
        score = math.min(score, abs(cx - jx) + abs(cy - jy))
      end
      if score > best_score then best_k, best_score = k, score end
    end
    local i = table.remove(candidates, best_k)
    local c = best_border_corridor(rooms, rooms[i], size, {})
    if c then
      exits[#exits + 1] = { id = #exits + 1, room = i, side = c.side, tiles = c.tiles }
      chosen[#chosen + 1] = i
      if rooms[i].role == "normal" then rooms[i].role = "exit" end
    end
  end
  if #exits == 0 then return nil end

  return {
    entrance = { room = entrance_room, side = entrance_path.side, tiles = entrance_path.tiles },
    treasure_room = treasure,
    exits = exits,
  }
end

-- Salles secrètes ----------------------------------------------------------

-- Petite salle collée à une salle existante, séparée par un seul mur (le mur secret)
local function add_secret_rooms(r, rooms, size, count, margin, forbidden, role)
  role = role or "secret"
  local secrets = {}
  local hosts = {}
  for i = 1, #rooms do
    if rooms[i].role == "normal" or rooms[i].role == "exit" then hosts[#hosts + 1] = i end
  end
  r:shuffle(hosts)
  for _, host_id in ipairs(hosts) do
    if #secrets >= count then break end
    local host = rooms[host_id]
    local sides = { "N", "E", "S", "W" }
    r:shuffle(sides)
    for _, side in ipairs(sides) do
      local w, h = r:int(3, 4), r:int(3, 4)
      local sr, wall
      if side == "N" then
        sr = { x = host.x + r:int(0, math.max(0, host.w - w)), y = host.y - 1 - h, w = w, h = h }
      elseif side == "S" then
        sr = { x = host.x + r:int(0, math.max(0, host.w - w)), y = host.y + host.h + 1, w = w, h = h }
      elseif side == "W" then
        sr = { x = host.x - 1 - w, y = host.y + r:int(0, math.max(0, host.h - h)), w = w, h = h }
      else
        sr = { x = host.x + host.w + 1, y = host.y + r:int(0, math.max(0, host.h - h)), w = w, h = h }
      end
      -- Mur secret : case du mur commun, alignée sur le milieu du chevauchement
      if side == "N" or side == "S" then
        local x0 = math.max(sr.x, host.x)
        local x1 = math.min(sr.x + sr.w - 1, host.x + host.w - 1)
        wall = { floor((x0 + x1) / 2), side == "N" and host.y - 1 or host.y + host.h }
      else
        local y0 = math.max(sr.y, host.y)
        local y1 = math.min(sr.y + sr.h - 1, host.y + host.h - 1)
        wall = { side == "W" and host.x - 1 or host.x + host.w, floor((y0 + y1) / 2) }
      end
      local ok = sr.x >= 2 and sr.y >= 2 and sr.x + sr.w <= size - 2 and sr.y + sr.h <= size - 2
      if ok then
        for k = 1, #rooms do
          if k ~= host_id and grid.rects_overlap(sr, rooms[k], margin) then ok = false; break end
        end
      end
      -- ni couloir, ni sortie, ni autre élément sur l'emprise de la salle secrète
      if ok then
        for yy = sr.y - 1, sr.y + sr.h do
          for xx = sr.x - 1, sr.x + sr.w do
            if forbidden[yy * size + xx + 1] then ok = false end
          end
        end
        if forbidden[wall[2] * size + wall[1] + 1] then ok = false end
      end
      if ok then
        sr.id = #rooms + 1
        sr.role = role
        sr.host = host_id
        rooms[#rooms + 1] = sr
        secrets[#secrets + 1] = { id = #secrets + 1, room = sr.id, host = host_id, wall = wall }
        break
      end
    end
  end
  return secrets
end

-- Point d'entrée -----------------------------------------------------------

function layout.build(r, size, p, cfg)
  local rooms = place_rooms(r, size, p, cfg.room_margin)
  if #rooms < p.rooms[1] - 1 then return nil, "salles insuffisantes" end
  local edges = build_graph(r, rooms, size, p, cfg)
  if not edges then return nil, "graphe non connexe" end
  local roles = assign_roles(r, rooms, edges, size, p)
  if not roles then return nil, "entrée ou sorties impossibles" end
  return {
    size = size,
    rooms = rooms,
    edges = edges,
    entrance = roles.entrance,
    treasure_room = roles.treasure_room,
    exits = roles.exits,
  }
end

-- Les salles secrètes sont ajoutées après les couloirs (elles doivent éviter leurs cases)
function layout.add_secrets(r, L, count, margin, forbidden)
  L.secrets = add_secret_rooms(r, L.rooms, L.size, count, margin, forbidden)
end

-- Salles au trésor : même construction que les salles secrètes (salle collée, un mur commun),
-- mais le mur reste un mur ordinaire, sans fissure, ouvert seulement par sa dalle
function layout.add_vaults(r, L, count, margin, forbidden)
  L.vaults = add_secret_rooms(r, L.rooms, L.size, count, margin, forbidden, "vault")
end

-- Salle hors du graphe des couloirs (secrète ou au trésor)
function layout.is_hidden_room(room)
  return room.role == "secret" or room.role == "vault"
end

return layout
