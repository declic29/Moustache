-- src/gen/collapse_plan.lua — Plan d'effondrement de la phase d'évasion (GAME_RULES.md §8.3, V7, V8).
-- Seuls des couloirs qui ne sont pas indispensables (leur retrait laisse toutes les salles reliées)
-- peuvent s'effondrer. L'entrée peut être bouchée (décision D06) s'il reste au moins une sortie.
-- Le compte à rebours est calculé sur l'état final (tous les éboulements survenus).
local grid = require("src.gen.grid")
local layout = require("src.gen.layout")

local collapse_plan = {}

local function main_rooms_connected(L, collapsed)
  local adj = layout.adjacency(L.rooms, L.edges, function(e) return not collapsed[e.id] end)
  local start = L.entrance.room
  local dist = layout.graph_bfs(adj, start)
  for i, room in ipairs(L.rooms) do
    if not layout.is_hidden_room(room) and dist[i] == nil then return false end
  end
  return true
end

-- Case du couloir à effondrer : au milieu, hors des salles et non partagée avec un autre couloir
local function collapse_tile(L, e, shared)
  local n = #e.tiles
  local order = {}
  local mid = math.floor((n + 1) / 2)
  for d = 0, n do
    if mid - d >= 1 then order[#order + 1] = mid - d end
    if d > 0 and mid + d <= n then order[#order + 1] = mid + d end
  end
  for _, k in ipairs(order) do
    local t = e.tiles[k]
    local inside = false
    for _, room in ipairs(L.rooms) do
      if grid.rect_contains(room, t[1], t[2]) then inside = true; break end
    end
    local idx = t[2] * L.size + t[1] + 1
    if not inside and shared[idx] == 1 and L.tiles[idx] == grid.FLOOR then
      return t[1], t[2], k
    end
  end
  return nil
end

function collapse_plan.build(r, L, p, cfg)
  -- Nombre de couloirs passant par chaque case (une case partagée n'est jamais effondrée)
  local shared = {}
  for _, e in ipairs(L.edges) do
    for _, t in ipairs(e.tiles) do
      local idx = t[2] * L.size + t[1] + 1
      shared[idx] = (shared[idx] or 0) + 1
    end
  end
  -- Les couloirs de l'entrée et des sorties comptent aussi : on n'effondre jamais un croisement
  local function count_path(list)
    for _, t in ipairs(list) do
      local idx = t[2] * L.size + t[1] + 1
      shared[idx] = (shared[idx] or 0) + 1
    end
  end
  count_path(L.entrance.tiles)
  for _, ex in ipairs(L.exits) do count_path(ex.tiles) end

  local events = {}
  local collapsed = {}
  local candidates = {}
  for _, e in ipairs(L.edges) do
    -- Un couloir de piège qui se referme est considéré comme déjà fermé
    if e.closing then collapsed[e.id] = true
    elseif e.lock == 0 then candidates[#candidates + 1] = e end
  end
  r:shuffle(candidates)
  local wanted = p.collapses
  for _, e in ipairs(candidates) do
    if #events >= wanted then break end
    collapsed[e.id] = true
    if main_rooms_connected(L, collapsed) then
      local x, y, k = collapse_tile(L, e, shared)
      if x then
        local blocked = { { x, y } }
        -- Couloir large : la deuxième voie est bouchée aussi
        if e.width == 2 then
          local ref = e.tiles[k + 1] or e.tiles[k - 1]
          if ref and ref[2] == y then blocked[2] = { x, y + 1 } else blocked[2] = { x + 1, y } end
        end
        events[#events + 1] = { kind = "corridor", edge = e.id, tiles = blocked }
      else
        collapsed[e.id] = nil
      end
    else
      collapsed[e.id] = nil
    end
  end

  -- Entrée bouchée (D06) : depuis le 06/12/2026, toujours, dès la prise de l'idole (un rocher tombe
  -- devant) : il faut sortir par une porte de sortie, avec la clé des sorties
  if r:chance_permille(cfg.entrance_collapse_permille) then
    events[#events + 1] = { kind = "entrance", tiles = { { L.entrance.tx, L.entrance.ty } } }
  end
  r:shuffle(events)

  -- État final : temps minimal du trésor à la sortie la plus proche encore ouverte
  local final_blocked = {}
  for _, pl in ipairs(L.plates or {}) do
    if pl.kind == "trap" then
      for _, t in ipairs(pl.spikes) do final_blocked[t[2] * L.size + t[1] + 1] = true end
    end
  end
  for _, ev in ipairs(events) do
    for _, t in ipairs(ev.tiles) do final_blocked[t[2] * L.size + t[1] + 1] = true end
  end
  local tiles, size = L.tiles, L.size
  local start = { L.treasure.ty * size + L.treasure.tx + 1 }
  local dist = grid.bfs(tiles, size, size, start, function(code, idx)
    if final_blocked[idx] then return false end
    return code == grid.FLOOR or code == grid.EXIT or code == grid.ENTRANCE or code == grid.DOOR
      or code == grid.SPIKES or code == grid.BRIDGE or code == grid.WATER
  end)
  local best = nil
  for idx, d in pairs(dist) do -- recherche d'un minimum : l'ordre est sans effet
    local code = tiles[idx]
    if (code == grid.EXIT or code == grid.ENTRANCE) and (not best or d < best) then best = d end
  end
  if not best then return nil, "aucune sortie atteignable après les éboulements" end

  local min_time = best * 16 / cfg.player_speed
  local countdown = math.max(cfg.countdown_min, math.ceil(min_time * p.countdown_factor))
  if cfg.countdown_fixed then countdown = cfg.countdown_fixed end -- labyrinthe bonus : 2 min (17/12/2026)

  -- Instants des éboulements, en dixièmes de seconde (entiers), répartis entre 20 % et 80 %
  local n = 0
  for _, ev in ipairs(events) do if not (ev.kind == "entrance" and cfg.entrance_blocked_at_start) then n = n + 1 end end
  local i = 0
  for _, ev in ipairs(events) do
    if ev.kind == "entrance" and cfg.entrance_blocked_at_start then
      ev.time_ds = 0 -- tout de suite, à l'alarme
    else
      i = i + 1
      local fraction_permille = 200 + math.floor(600 * i / (n + 1))
      ev.time_ds = math.floor(countdown * 10 * fraction_permille / 1000)
    end
  end

  L.collapse_plan = {
    countdown = countdown,
    min_escape_time = min_time,
    min_escape_tiles = best,
    events = events,
  }
  return true
end

return collapse_plan
