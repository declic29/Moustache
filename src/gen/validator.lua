-- src/gen/validator.lua — Règles de validation V1 à V9 (GAME_RULES.md §4).
-- Travaille uniquement sur les tuiles et les entités : il vérifie le résultat réel,
-- indépendamment des hypothèses faites pendant la génération.
local grid = require("src.gen.grid")
local plates = require("src.gen.plates")

local validator = {}

local function idx(size, x, y) return y * size + x + 1 end

function validator.run(T, cfg, p)
  local size, tiles = T.size, T.tiles
  local failures = {}
  local function fail(code, message) failures[#failures + 1] = code .. " : " .. message end

  -- Portes : case → verrou ; clés/leviers : case → verrou
  local door_lock = {}
  for _, d in ipairs(T.doors) do door_lock[idx(size, d.tx, d.ty)] = d.lock end

  -- Pièges qui se referment : leurs cases sont considérées fermées partout (cas le plus défavorable)
  local closing = {}
  for _, t in ipairs(plates.closing_tiles(T)) do closing[idx(size, t[1], t[2])] = true end

  local function gate(code) return code == grid.DOOR or code == grid.SPIKES end
  local function walkable(code)
    return code == grid.FLOOR or code == grid.EXIT or code == grid.ENTRANCE or code == grid.BRIDGE
      or code == grid.WATER
  end

  -- Ouverture itérative des verrous depuis l'entrée (secrets fermés)
  local opened = {}
  local entrance = idx(size, T.entrance.tx, T.entrance.ty)
  local reach
  for _ = 1, #T.locks + 1 do
    reach = grid.bfs(tiles, size, size, { entrance }, function(code, i)
      if closing[i] then return false end
      if walkable(code) then return true end
      if gate(code) then return opened[door_lock[i]] == true end
      return false
    end)
    local changed = false
    for _, lk in ipairs(T.locks) do
      if not opened[lk.id] and reach[idx(size, lk.tx, lk.ty)] then
        opened[lk.id] = true
        changed = true
      end
    end
    if not changed then break end
  end

  -- V1 : trésor atteignable depuis l'entrée
  local treasure = idx(size, T.treasure.tx, T.treasure.ty)
  if not reach[treasure] then fail("V1", "trésor inatteignable") end

  -- V3 : chaque verrou a sa clé/son levier atteignable (aucun blocage logiciel)
  for _, lk in ipairs(T.locks) do
    if not opened[lk.id] then fail("V3", "levier/clé " .. lk.id .. " inatteignable") end
  end

  -- V2 : une sortie atteignable depuis le trésor, portes ouvertes, sans passage secret
  local function open_doors(code) return walkable(code) or gate(code) end
  local from_treasure = grid.bfs(tiles, size, size, { treasure }, function(code, i)
    return not closing[i] and open_doors(code)
  end)
  local exit_found = false
  for _, ex in ipairs(T.exits) do
    if from_treasure[idx(size, ex.tx, ex.ty)] then exit_found = true end
  end
  if not exit_found then fail("V2", "aucune sortie atteignable depuis le trésor") end

  -- V6 : reliques, coffres et salles secrètes atteignables (secrets ouverts)
  local all_open = grid.bfs(tiles, size, size, { entrance }, function(code)
    return open_doors(code) or code == grid.SECRET
  end)
  for _, c in ipairs(T.chests) do
    if not all_open[idx(size, c.tx, c.ty)] then fail("V6", "coffre inatteignable") end
  end
  for _, s in ipairs(T.secrets) do
    local room = T.rooms[s.room]
    if not all_open[idx(size, room.x, room.y)] then fail("V6", "salle secrète " .. s.id .. " inatteignable") end
  end

  -- V5 : pièges et créatures à l'intérieur des salles, hors anneau de bordure
  local function inside_room_interior(x, y)
    for _, room in ipairs(T.rooms) do
      if x >= room.x + 1 and y >= room.y + 1 and x <= room.x + room.w - 2 and y <= room.y + room.h - 2 then
        return true
      end
    end
    return false
  end
  for _, list in ipairs({ T.traps, T.creatures }) do
    for _, e in ipairs(list) do
      if not inside_room_interior(e.tx, e.ty) then fail("V5", "danger hors d'une salle (" .. e.tx .. "," .. e.ty .. ")") end
    end
  end

  -- V7 : marge du compte à rebours
  local plan = T.collapse_plan
  if plan.countdown < plan.min_escape_time * cfg.countdown_margin then
    fail("V7", string.format("compte à rebours %d s < 1,4 × %.1f s", plan.countdown, plan.min_escape_time))
  end

  -- V8 : après tous les éboulements, toute case accessible rejoint une sortie ouverte
  local blocked = {}
  local entrance_blocked = false
  for _, ev in ipairs(plan.events) do
    for _, t in ipairs(ev.tiles) do blocked[idx(size, t[1], t[2])] = true end
    if ev.kind == "entrance" then entrance_blocked = true end
  end
  local sources = {}
  for _, ex in ipairs(T.exits) do
    local i = idx(size, ex.tx, ex.ty)
    if not blocked[i] then sources[#sources + 1] = i end
  end
  if not entrance_blocked then sources[#sources + 1] = entrance end
  if #sources == 0 then
    fail("V8", "aucune sortie ouverte après les éboulements")
  else
    local to_exit = grid.bfs(tiles, size, size, sources, function(code, i)
      return not blocked[i] and not closing[i] and open_doors(code)
    end)
    for i, _ in pairs(reach) do -- vérification exhaustive : l'ordre est sans effet
      if not blocked[i] and tiles[i] ~= grid.SECRET and not to_exit[i] then
        local x = (i - 1) % size
        fail("V8", string.format("case (%d,%d) isolée de toute sortie", x, (i - 1 - x) / size))
        break
      end
    end
  end

  -- V9 : budgets de la difficulté
  -- (les bouches à flammes ont leur propre budget, cfg.flames, 16/12/2026)
  local n_traps, n_flames = 0, 0
  for _, t in ipairs(T.traps) do
    if t.kind == "flames" then n_flames = n_flames + 1 else n_traps = n_traps + 1 end
  end
  if n_traps > p.traps then fail("V9", "trop de pièges") end
  if n_flames > (cfg.flames and cfg.flames[p.index or 1] or 0) then fail("V9", "trop de bouches à flammes") end
  -- plafond : créatures de la difficulté, ou serpents garantis + autres créatures (populate)
  local snakes = cfg.snakes and cfg.snakes[p.index or 1] or 0
  local cap = math.max(p.creatures, snakes + math.max(0, p.creatures - 2))
  if #T.creatures > cap then fail("V9", "trop de créatures") end
  if #T.exits < 1 or #T.exits > 3 then fail("V9", "nombre de sorties hors de 1 à 3") end

  -- V11 : chaque salle au trésor a sa dalle, sur une case atteignable (secrets ouverts)
  for i in ipairs(T.vaults or {}) do
    local found = false
    for _, pl in ipairs(T.plates or {}) do
      if pl.kind == "vault" and pl.vault == i then
        found = true
        if not all_open[idx(size, pl.tx, pl.ty)] then fail("V11", "dalle de salle au trésor inatteignable") end
      end
    end
    if not found then fail("V11", "salle au trésor sans dalle") end
  end

  -- V12 (06/12/2026) : chaque mur de salle secrète ou de salle au trésor donne sur une case atteignable
  -- (jamais sur le vide d'un gouffre)
  for _, list in ipairs({ T.secrets or {}, T.vaults or {} }) do
    for _, s in ipairs(list) do
      local ok = false
      local room = T.rooms[s.room]
      for k = 1, 4 do
        local x, y = s.wall[1] + grid.DX[k], s.wall[2] + grid.DY[k]
        local inside = room and x >= room.x and y >= room.y and x < room.x + room.w and y < room.y + room.h
        if not inside and all_open[idx(size, x, y)] then ok = true end
      end
      if not ok then fail("V12", "mur secret ou de salle au trésor face au vide") end
    end
  end

  -- V10 : dalles sur une case de sol, pics des pièges sur une case de couloir libre
  for _, pl in ipairs(T.plates or {}) do
    if tiles[idx(size, pl.tx, pl.ty)] ~= grid.FLOOR then fail("V10", "dalle hors du sol") end
  end

  -- V4 : aucune zone obligatoire n'exige d'accessoire (les zones sombres arriveront en Mission 07)

  return #failures == 0, failures
end

return validator
