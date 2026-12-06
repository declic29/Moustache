-- src/gen/populate.lua — Placement des éléments : or, coffres, relique, pièges, créatures (marqueurs).
-- Les comportements viendront en Missions 06 et 07 ; ici seuls l'emplacement et le type sont fixés.
-- Règle V5 : pièges et créatures uniquement à l'intérieur des salles (jamais dans un couloir,
-- jamais sur l'anneau de cases qui borde la salle, où débouchent les couloirs).
local populate = {}

function populate.run(r, L, p, cfg)
  local size = L.size
  local occupied = {}
  local function key(x, y) return y * size + x + 1 end
  local function free(x, y) return not occupied[key(x, y)] end
  local function take(x, y) occupied[key(x, y)] = true end

  -- Cases déjà réservées : artefact, leviers/clés
  take(L.treasure.tx, L.treasure.ty)
  for _, lk in ipairs(L.locks) do take(lk.tx, lk.ty) end
  for _, pl in ipairs(L.plates or {}) do take(pl.tx, pl.ty) end
  for _, t in ipairs(require("src.gen.chasms").tiles(L)) do take(t[1], t[2]) end -- gouffres et ponts
  for _, t in ipairs(require("src.gen.rivers").tiles(L)) do take(t[1], t[2]) end -- rivières et berges

  local function interior_tiles(room, inset)
    local list = {}
    for y = room.y + inset, room.y + room.h - 1 - inset do
      for x = room.x + inset, room.x + room.w - 1 - inset do
        if free(x, y) then list[#list + 1] = { x, y } end
      end
    end
    return list
  end

  local function place_in(room, inset)
    local list = interior_tiles(room, inset)
    if #list == 0 then return nil end
    local t = r:pick(list)
    take(t[1], t[2])
    return t[1], t[2]
  end

  L.gold, L.chests, L.relics, L.traps, L.creatures = {}, {}, {}, {}, {}

  -- Or : quelques pièces par salle (pas dans les salles secrètes : elles ont un coffre)
  for _, room in ipairs(L.rooms) do
    if room.role ~= "secret" and room.role ~= "vault" then
      local n = r:int(p.coins_per_room[1], p.coins_per_room[2])
      for _ = 1, n do
        local x, y = place_in(room, 0)
        if x then L.gold[#L.gold + 1] = { tx = x, ty = y, value = 1 } end
      end
    end
  end

  -- Salles au trésor : remplies de pièces (elles disparaissent peu après l'ouverture du mur)
  for i, v in ipairs(L.vaults or {}) do
    local n = r:int(cfg.vault_coins[1], cfg.vault_coins[2])
    for _ = 1, n do
      local x, y = place_in(L.rooms[v.room], 0)
      if x then L.gold[#L.gold + 1] = { tx = x, ty = y, value = 1, vault = i } end
    end
  end

  -- Coffres : un par salle secrète, plus un coffre ordinaire dans une salle normale
  for _, s in ipairs(L.secrets) do
    local x, y = place_in(L.rooms[s.room], 0)
    if x then L.chests[#L.chests + 1] = { tx = x, ty = y, secret = s.id, content = "gold" } end
  end
  local normals = {}
  for i, room in ipairs(L.rooms) do
    if room.role == "normal" or room.role == "exit" then normals[#normals + 1] = i end
  end
  if #normals > 0 then
    local x, y = place_in(L.rooms[r:pick(normals)], 1)
    if x then L.chests[#L.chests + 1] = { tx = x, ty = y, content = "gold" } end
  end

  -- Relique : dans le coffre de la première salle secrète (récompense de l'exploration)
  if #L.chests > 0 and L.chests[1].secret then
    L.chests[1].content = "relic"
    L.relics[#L.relics + 1] = { chest = 1, tx = L.chests[1].tx, ty = L.chests[1].ty }
  end

  -- Pièges et créatures : salles d'au moins 4×4, hors entrée et trésor, case intérieure (anneau exclu)
  local hosts = {}
  for i, room in ipairs(L.rooms) do
    if (room.role == "normal" or room.role == "exit") and room.w >= 4 and room.h >= 4 then
      hosts[#hosts + 1] = i
    end
  end
  if #hosts > 0 then
    for _ = 1, p.traps do
      local x, y = place_in(L.rooms[r:pick(hosts)], 1)
      if x then L.traps[#L.traps + 1] = { tx = x, ty = y, kind = r:pick(cfg.trap_kinds) } end
    end
    -- Serpents garantis (cfg.snakes), puis les autres créatures (scorpions ; plus d'araignées depuis le 06/12/2026)
    local snakes = cfg.snakes and cfg.snakes[p.index or 1] or 0
    local others = {}
    for _, k in ipairs(cfg.creature_kinds) do if k ~= "snake" then others[#others + 1] = k end end
    local total = math.max(p.creatures, snakes + math.max(0, p.creatures - 2))
    -- 06/12/2026 : jamais une créature sur un piège ni juste à côté (un serpent endormi cacherait le piège)
    local function near_trap(x, y)
      for _, t in ipairs(L.traps) do
        if math.abs(t.tx - x) <= 1 and math.abs(t.ty - y) <= 1 then return true end
      end
      return false
    end
    local function place_creature(room)
      local list = {}
      for _, c in ipairs(interior_tiles(room, 1)) do
        if not near_trap(c[1], c[2]) then list[#list + 1] = c end
      end
      if #list == 0 then return nil end
      local c = r:pick(list)
      take(c[1], c[2])
      return c[1], c[2]
    end
    for n = 1, total do
      local x, y = place_creature(L.rooms[r:pick(hosts)])
      local kind = n <= snakes and "snake" or (#others > 0 and r:pick(others) or r:pick(cfg.creature_kinds))
      if x then L.creatures[#L.creatures + 1] = { tx = x, ty = y, kind = kind } end
    end
  end
end

return populate
