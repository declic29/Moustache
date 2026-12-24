-- src/game/temple_state.lua — État vivant d'un temple pendant une visite (Mission 06). Lua pur.
-- Or, clés anciennes, leviers, portes, coffres, passages secrets, découverte des sorties,
-- et choix de la cible d'interaction (assistance de proximité, bouton contextuel).
--
-- Deux niveaux d'état (décision D15 : seules les portes de raccourci resteraient ouvertes entre
-- deux visites ; il n'y en a pas encore) :
--   progress (permanent, sauvegardé dans la partie) : or ramassé, coffres ouverts, secrets trouvés,
--            sorties découvertes, reliques prises.
--   visit    (une visite, sauvegardé dans l'instantané de reprise) : clés tenues, leviers tirés et
--            dalles de verrou enfoncées (« levers »), portes et herses ouvertes, dalles surprise
--            déclenchées. Remis à zéro quand on entre à nouveau dans le temple.
-- Toutes les listes sauvegardées sont des tableaux d'indices (codec sûr, ordre stable).
--
-- Le module ne dessine rien et ne touche pas à LÖVE : il modifie la carte (portes, murs secrets)
-- et produit des événements que la scène traduit en messages, sauts de joie, secousses, sauvegardes.
local GridMap = require("src.game.grid_map")
local rng = require("src.core.rng")
local default_cfg = require("data.interactions")

local TempleState = {}
TempleState.__index = TempleState

-- Directions du joueur (1=E … 8=NE) → décalage d'une case
local FACING_DELTA = {
  { 1, 0 }, { 1, 1 }, { 0, 1 }, { -1, 1 }, { -1, 0 }, { -1, -1 }, { 0, -1 }, { 1, -1 },
}

local function list_to_set(list)
  local set = {}
  for _, v in ipairs(list) do set[v] = true end
  return set
end

-- Ajoute v à la liste et à l'ensemble s'il n'y est pas déjà. Retourne vrai si ajouté.
local function mark(list, set, v)
  if set[v] then return false end
  set[v] = true
  list[#list + 1] = v
  return true
end

-- options :
--   progress    : table permanente du temple (entry.progress), complétée et modifiée sur place
--   visit       : état de visite repris d'un instantané (facultatif)
--   progression : table de progression de la partie (gold_total, relics), modifiée sur place
--   temple_key  : identifiant du temple (reliques)
--   cfg         : réglages (tests)
function TempleState.new(temple, map, options)
  options = options or {}
  local self = setmetatable({}, TempleState)
  self.temple, self.map = temple, map
  self.cfg = options.cfg or default_cfg
  self.temple_key = options.temple_key or "?"
  self.progression = options.progression or { gold_total = 0, relics = {} }
  self.progression.relics = self.progression.relics or {}

  local p = options.progress or {}
  p.gold_taken = p.gold_taken or {}
  p.chests_opened = p.chests_opened or {}
  p.secrets_found = p.secrets_found or {}
  p.exits_discovered = p.exits_discovered or {}
  p.relics_taken = p.relics_taken or {}
  p.vaults_opened = p.vaults_opened or {}
  p.vaults_closed = p.vaults_closed or {}
  p.gold_lost = p.gold_lost or {}
  self.progress = p

  local v = options.visit or {}
  self.visit = { keys = v.keys or {}, levers = v.levers or {}, doors = v.doors or {}, plates = v.plates or {},
                 relics = v.relics or {}, -- reliques prises pendant cette visite (D08)
                 key_chests = v.key_chests or {} } -- coffres des clés anciennes ouverts (verrous)
  temple.plates = temple.plates or {} -- temples générés avant la version 2 du générateur
  temple.vaults = temple.vaults or {} -- … et avant la version 4

  self.gold_taken = list_to_set(p.gold_taken)
  self.chests_opened = list_to_set(p.chests_opened)
  self.secrets_found = list_to_set(p.secrets_found)
  self.exits_discovered = list_to_set(p.exits_discovered)
  self.relics_taken = list_to_set(p.relics_taken)
  self.vaults_opened = list_to_set(p.vaults_opened)
  self.vaults_closed = list_to_set(p.vaults_closed)
  self.gold_lost = list_to_set(p.gold_lost)
  -- Salles au trésor en cours (temps restant avant que les pièces disparaissent), reprises de l'instantané
  self.vault_timers = {}
  for _, vt in ipairs(v.vault_timers or {}) do self.vault_timers[vt[1]] = vt[2] end
  self.keys = list_to_set(self.visit.keys)
  self.levers = list_to_set(self.visit.levers)
  self.doors_open = list_to_set(self.visit.doors)
  self.plates_pressed = list_to_set(self.visit.plates)
  self.key_chests_open = list_to_set(self.visit.key_chests)
  self.artifact_taken = p.artifact_taken == true -- artefact déjà rapporté (D07 : exploration libre)
  -- Fragment de carte (D29, 04/12/2026) : dans un coffre choisi d'après la seed du temple,
  -- de préférence un coffre ordinaire (le coffre de la salle secrète garde sa relique)
  self.world = options.world or "jungle"
  self.fragment_taken = p.fragment_taken == true
  -- Un objet par coffre (07/12/2026) : relique, carte, vêtement et or ne partagent jamais un coffre.
  -- S'il n'y a pas de coffre libre, un coffre est ajouté dans une salle ordinaire (les coffres ne
  -- bloquent pas le passage) ; sa case est gardée dans la progression du temple (progress.extra_chests).
  p.extra_chests = p.extra_chests or {}
  for _, ec in ipairs(p.extra_chests) do self:restore_extra_chest(ec) end
  local function free_chests(except)
    local out = {}
    for i, c in ipairs(temple.chests) do
      if c.content ~= "relic" and i ~= except then out[#out + 1] = i end
    end
    return out
  end
  local candidates = free_chests()
  if temple.bonus or temple.pyramid then candidates = {} -- labyrinthe bonus : uniquement des pièces (16/12/2026) ; pyramide : rien
  elseif #candidates == 0 then candidates = { self:add_extra_chest("fragment") } end
  if #candidates > 0 then
    self.fragment_chest = candidates[rng.hash32(temple.seed or 0, 4242) % #candidates + 1]
  end
  -- Vêtement du chat (data/garments.lua, 07/12/2026) : le prochain pas encore trouvé, dans son propre
  -- coffre (jamais celui de la carte ni de la relique). Un labyrinthe ne donne qu'un vêtement.
  self.garment_taken = p.garment_taken == true
  if not self.garment_taken and options.temple_key and not temple.bonus and not temple.pyramid then
    local owned = {}
    -- vêtements du monde de ce temple seulement (17/12/2026)
    self.garment = require("src.progression.garments").next_for(self.progression.garments, self.world)
  end
  if self.garment then
    local free = free_chests(self.fragment_chest)
    for _, ec in ipairs(p.extra_chests) do -- coffre déjà ajouté pour le vêtement à une visite précédente
      if ec.kind == "garment" then free = { self:chest_index_at(ec.tx, ec.ty) } end
    end
    if #free == 0 then free = { self:add_extra_chest("garment") } end
    if #free > 0 then self.garment_chest = free[rng.hash32(temple.seed or 0, 777) % #free + 1] end
  end
  self.carrying = false                         -- vrai pendant l'évasion

  -- Index par case (une case porte au plus un élément de chaque sorte)
  local w = map.w
  local function idx(tx, ty) return ty * w + tx + 1 end
  self.gold_at, self.chest_at, self.lock_at, self.door_at, self.secret_at = {}, {}, {}, {}, {}
  for i, g in ipairs(temple.gold) do self.gold_at[idx(g.tx, g.ty)] = i end
  for i, c in ipairs(temple.chests) do self.chest_at[idx(c.tx, c.ty)] = i end
  for i, l in ipairs(temple.locks) do self.lock_at[idx(l.tx, l.ty)] = i end
  for i, d in ipairs(temple.doors) do self.door_at[idx(d.tx, d.ty)] = i end
  for i, s in ipairs(temple.secrets) do self.secret_at[idx(s.wall[1], s.wall[2])] = i end
  self.plate_at = {}
  for i, pl in ipairs(temple.plates) do self.plate_at[idx(pl.tx, pl.ty)] = i end
  self.lock_by_id = {}
  for i, l in ipairs(temple.locks) do self.lock_by_id[l.id] = i end

  self.events = {}
  -- Salle ouverte lors d'une visite précédente sans minuteur repris : ses pièces ont disparu
  for i in ipairs(temple.vaults) do
    if self.vaults_opened[i] and not self.vaults_closed[i] and not self.vault_timers[i] then
      self:close_vault(i, true)
    end
  end
  self.events = {}
  self.target = nil
  self.last_tx, self.last_ty = nil, nil
  self:apply_to_map()
  return self
end

-- Reporte l'état sur la carte (au chargement) : portes ouvertes, murs secrets révélés
local function open_code(door)
  return door.kind == "spikes" and GridMap.SPIKES_DOWN or GridMap.DOOR_OPEN
end

function TempleState:apply_to_map()
  for i, d in ipairs(self.temple.doors) do
    if self.doors_open[i] then self.map:set(d.tx, d.ty, open_code(d)) end
  end
  for i, pl in ipairs(self.temple.plates) do
    if pl.kind == "trap" and self.plates_pressed[i] then
      for _, t in ipairs(pl.spikes) do self.map:set(t[1], t[2], GridMap.SPIKES) end
    end
  end
  for i, s in ipairs(self.temple.secrets) do
    if self.secrets_found[i] then self.map:set(s.wall[1], s.wall[2], GridMap.FLOOR) end
  end
  for i, v in ipairs(self.temple.vaults or {}) do
    if self.vaults_opened[i] then self.map:set(v.wall[1], v.wall[2], GridMap.FLOOR) end
  end
end

function TempleState:emit(kind, data)
  data = data or {}
  data.type = kind
  self.events[#self.events + 1] = data
end

-- Retourne les événements produits depuis le dernier appel, et vide la file
function TempleState:take_events()
  local ev = self.events
  self.events = {}
  return ev
end

-- Instantané de l'état de visite (pour la reprise)
function TempleState:visit_snapshot()
  local function copy(t) local c = {} for i, v in ipairs(t) do c[i] = v end return c end
  local timers = {}
  for i, t in pairs(self.vault_timers) do timers[#timers + 1] = { i, t } end
  table.sort(timers, function(a, b) return a[1] < b[1] end)
  return { keys = copy(self.visit.keys), levers = copy(self.visit.levers), doors = copy(self.visit.doors),
           plates = copy(self.visit.plates), relics = copy(self.visit.relics), vault_timers = timers,
           key_chests = copy(self.visit.key_chests) }
end

-- Clés anciennes tenues (sans la clé des sorties, affichée à part)
function TempleState:key_count()
  local n = 0
  for _, id in ipairs(self.visit.keys) do
    local li = self.lock_by_id[id]
    if not (li and self.temple.locks[li].exit) then n = n + 1 end
  end
  return n
end

-- Clé des sorties (06/12/2026) : tenue pendant cette visite ? nil si le temple n'a pas de portes de sortie
function TempleState:has_exit_key()
  for _, l in ipairs(self.temple.locks) do
    if l.exit then return self.keys[l.id] == true end
  end
  return nil
end

function TempleState:lock_of_door(door_index)
  local d = self.temple.doors[door_index]
  local li = self.lock_by_id[d.lock]
  return li and self.temple.locks[li] or nil
end

-- Actions élémentaires ---------------------------------------------------------

function TempleState:open_door(i)
  if not mark(self.visit.doors, self.doors_open, i) then return false end
  local d = self.temple.doors[i]
  self.map:set(d.tx, d.ty, open_code(d))
  self:emit("tile_changed", { tx = d.tx, ty = d.ty })
  return true
end

function TempleState:take_gold(i)
  if self.gold_lost[i] then return end
  if not mark(self.progress.gold_taken, self.gold_taken, i) then return end
  local value = self.temple.gold[i].value or 1
  self.progression.gold_total = (self.progression.gold_total or 0) + value
  self:emit("gold", { value = value })
  local taken, total = self:gold_status()
  if taken == total and not self.progress.all_gold then
    self.progress.all_gold = true
    self:emit("all_gold", { total = total })
  end
end

-- Or du temple : pris, total, perdu (pièces des salles au trésor évaporées)
function TempleState:gold_status()
  local taken, total, lost = 0, 0, 0
  for i, g in ipairs(self.temple.gold) do
    local v = g.value or 1
    total = total + v
    if self.gold_taken[i] then taken = taken + v elseif self.gold_lost[i] then lost = lost + v end
  end
  return taken, total, lost
end

-- Salles au trésor ---------------------------------------------------------------

function TempleState:open_vault(i)
  if not mark(self.progress.vaults_opened, self.vaults_opened, i) then return end
  local v = self.temple.vaults[i]
  self.map:set(v.wall[1], v.wall[2], GridMap.FLOOR)
  self.vault_timers[i] = self.cfg.vault_time
  self:emit("tile_changed", { tx = v.wall[1], ty = v.wall[2] })
  self:emit("vault_open", { vault = i, tx = v.wall[1], ty = v.wall[2] })
end

-- Fin du temps : les pièces restantes de la salle s'évaporent (définitivement)
function TempleState:close_vault(i, silent)
  self.vault_timers[i] = nil
  mark(self.progress.vaults_closed, self.vaults_closed, i)
  local lost = {}
  for g, gold in ipairs(self.temple.gold) do
    if gold.vault == i and not self.gold_taken[g] and mark(self.progress.gold_lost, self.gold_lost, g) then
      lost[#lost + 1] = { gold.tx, gold.ty }
    end
  end
  if not silent then self:emit("vault_vanish", { vault = i, tiles = lost, lost = #lost }) end
end

-- Temps restant de la salle au trésor la plus pressée (nil si aucune)
function TempleState:vault_time_left()
  local best
  for _, t in pairs(self.vault_timers) do
    if not best or t < best then best = t end
  end
  return best
end

-- À appeler à chaque pas, avec le temps du temple (ralenti par le sablier)
function TempleState:tick(dt)
  for i, t in pairs(self.vault_timers) do
    t = t - dt
    if t <= 0 then
      self:close_vault(i)
    else
      self.vault_timers[i] = t
    end
  end
end

function TempleState:take_key(lock_index)
  local l = self.temple.locks[lock_index]
  if not mark(self.visit.keys, self.keys, l.id) then return end
  self:emit("key", { lock = l.id, exit = l.exit })
end

-- Levier tiré ou dalle de verrou enfoncée : ouvre toutes les portes/herses du verrou
function TempleState:pull_lever(lock_index)
  local l = self.temple.locks[lock_index]
  if not mark(self.visit.levers, self.levers, l.id) then return end
  local opened = 0
  for i, d in ipairs(self.temple.doors) do
    if d.lock == l.id and self:open_door(i) then opened = opened + 1 end
  end
  self:emit(l.kind == "plate" and "plate" or "lever", { lock = l.id, opened = opened })
end

-- Vrai si la boîte du joueur chevauche la case (tx, ty)
local function box_on_tile(x, y, hw, hh, tx, ty, ts)
  return x + hw > tx * ts and x - hw < (tx + 1) * ts and y + hh > ty * ts and y - hh < (ty + 1) * ts
end

-- Dalle surprise sous le joueur. Retourne vrai si elle a été déclenchée.
function TempleState:press_plate(i, x, y, hw, hh)
  if self.plates_pressed[i] then return false end
  local pl, ts = self.temple.plates[i], self.map.tile_size
  if pl.kind == "trap" then
    -- Les pics ne se lèvent jamais sur le joueur : on attend qu'il ne touche plus leur case
    for _, t in ipairs(pl.spikes) do
      if box_on_tile(x, y, hw, hh, t[1], t[2], ts) then return false end
    end
    mark(self.visit.plates, self.plates_pressed, i)
    for _, t in ipairs(pl.spikes) do
      self.map:set(t[1], t[2], GridMap.SPIKES)
      self:emit("tile_changed", { tx = t[1], ty = t[2], spikes = true })
    end
    self:emit("trap_closed", { plate = i })
  elseif pl.kind == "vault" then
    mark(self.visit.plates, self.plates_pressed, i)
    self:emit("plate_click", { plate = i })
    self:open_vault(pl.vault)
  else
    mark(self.visit.plates, self.plates_pressed, i)
    self:emit("plate_click", { plate = i })
    if pl.secret and not self.secrets_found[pl.secret] then self:reveal_secret(pl.secret) end
  end
  return true
end

function TempleState:chest_index_at(tx, ty)
  for i, c in ipairs(self.temple.chests) do
    if c.tx == tx and c.ty == ty then return i end
  end
end

-- Coffre ajouté (visite précédente) : remis dans la liste s'il n'y est pas déjà
function TempleState:restore_extra_chest(ec)
  if not self:chest_index_at(ec.tx, ec.ty) then
    local list = self.temple.chests
    list[#list + 1] = { tx = ec.tx, ty = ec.ty, content = "gold", extra = ec.kind }
  end
end

-- Ajoute un coffre pour un objet qui n'a pas de coffre libre : case de sol libre au cœur d'une salle
-- ordinaire, choisie d'après la seed (toujours la même pour ce temple). Retourne son indice (ou nil).
function TempleState:add_extra_chest(kind)
  local t, map = self.temple, self.map
  local busy = {}
  local function mark(x, y) if x and y then busy[y * 10000 + x] = true end end
  for _, list in ipairs({ t.gold, t.chests, t.locks, t.doors, t.plates or {}, t.traps or {}, t.creatures or {},
                          t.exits or {} }) do
    for _, o in ipairs(list) do mark(o.tx, o.ty) end
  end
  mark(t.entrance and t.entrance.tx, t.entrance and t.entrance.ty)
  mark(t.treasure and t.treasure.tx, t.treasure and t.treasure.ty)
  -- 1) salle ordinaire, à l'écart des objets ; 2) salle ordinaire ; 3) toute salle sauf celle de l'idole
  local spots = {}
  for pass = 1, 3 do
    for _, room in ipairs(t.rooms or {}) do
      local ok_room = (room.role == "normal" or room.role == "exit") or (pass == 3 and room.role ~= "treasure")
      if ok_room then
        for y = room.y + 1, room.y + room.h - 2 do
          for x = room.x + 1, room.x + room.w - 2 do
            if map:get(x, y) == GridMap.FLOOR and not busy[y * 10000 + x] then
              local around = true -- jamais collé à un objet (1re passe)
              if pass == 1 then
                for dy = -1, 1 do for dx = -1, 1 do
                  if busy[(y + dy) * 10000 + x + dx] then around = false end
                end end
              end
              if around then spots[#spots + 1] = { x, y } end
            end
          end
        end
      end
    end
    if #spots > 0 then break end
  end
  if #spots == 0 then return nil end
  local spot = spots[rng.hash32(t.seed or 0, 9191, #self.progress.extra_chests) % #spots + 1]
  local ec = { kind = kind, tx = spot[1], ty = spot[2] }
  local list = self.progress.extra_chests
  list[#list + 1] = ec
  self:restore_extra_chest(ec)
  return self:chest_index_at(ec.tx, ec.ty)
end

function TempleState:open_chest(i)
  if not mark(self.progress.chests_opened, self.chests_opened, i) then return end
  local c = self.temple.chests[i]
  if c.content == "relic" then
    local relic_index
    for r, relic in ipairs(self.temple.relics) do
      if relic.chest == i then relic_index = r end
    end
    if relic_index and mark(self.progress.relics_taken, self.relics_taken, relic_index) then
      local list = self.progression.relics
      list[#list + 1] = { temple = self.temple_key, relic = relic_index }
      local vr = self.visit.relics
      vr[#vr + 1] = relic_index
    end
    self:emit("relic", { chest = i, secret = c.secret ~= nil })
  elseif i == self.fragment_chest or i == self.garment_chest then
    self:emit("chest", { chest = i, value = 0, secret = c.secret ~= nil })
  else
    local value = self.cfg.chest_gold
    self.progression.gold_total = (self.progression.gold_total or 0) + value
    self:emit("chest", { chest = i, value = value, secret = c.secret ~= nil })
  end
  if i == self.fragment_chest and not self.fragment_taken then
    self:emit("fragment_out", { chest = i })
  end
  if self:garment_waiting() then self:emit("garment_out", { chest = i, garment = self.garment }) end
end

-- Vêtement sorti de son coffre (coffre ouvert, vêtement pas encore ramassé ; après le fragment s'ils
-- partagent le coffre)
function TempleState:garment_waiting()
  local c = self.garment_chest
  return c ~= nil and not self.garment_taken and self.chests_opened[c] == true
    and not (c == self.fragment_chest and self:fragment_waiting())
end

function TempleState:take_garment()
  if not self:garment_waiting() then return end
  self.garment_taken = true
  self.progress.garment_taken = true
  self.progress.garment_id = self.garment.id
  local prog = self.progression
  prog.garments = prog.garments or {}
  local known = false
  for _, id in ipairs(prog.garments) do if id == self.garment.id then known = true end end
  if not known then prog.garments[#prog.garments + 1] = self.garment.id end
  self:emit("garment", { garment = self.garment })
end

-- Coffre de clé ancienne (à la place de la clé posée au sol) : s'ouvre, la clé en sort et flotte
function TempleState:open_key_chest(lock_index)
  local l = self.temple.locks[lock_index]
  if not mark(self.visit.key_chests, self.key_chests_open, l.id) then return end
  self:emit("key_chest_open", { lock = l.id, index = lock_index })
end

function TempleState:key_waiting(lock_index)
  local l = self.temple.locks[lock_index]
  return self.key_chests_open[l.id] and not self.keys[l.id]
end

-- Fragment sorti de son coffre (coffre ouvert, fragment pas encore ramassé)
function TempleState:fragment_waiting()
  return self.fragment_chest ~= nil and self.chests_opened[self.fragment_chest] and not self.fragment_taken
end

function TempleState:take_fragment()
  if not self:fragment_waiting() then return end
  self.fragment_taken = true
  self.progress.fragment_taken = true
  local prog = self.progression
  prog.fragments = prog.fragments or {}
  prog.fragments[self.world] = prog.fragments[self.world] or {}
  local list = prog.fragments[self.world]
  local known = false
  for _, k in ipairs(list) do if k == self.temple_key then known = true end end
  if not known then list[#list + 1] = self.temple_key end
  self:emit("fragment", { count = #list })
  if self.garment_chest == self.fragment_chest and self:garment_waiting() then
    self:emit("garment_out", { chest = self.garment_chest, garment = self.garment })
  end
end

function TempleState:reveal_secret(i)
  if not mark(self.progress.secrets_found, self.secrets_found, i) then return false end
  local s = self.temple.secrets[i]
  self.map:set(s.wall[1], s.wall[2], GridMap.FLOOR)
  self:emit("tile_changed", { tx = s.wall[1], ty = s.wall[2] })
  self:emit("secret", { secret = i, found = #self.progress.secrets_found, total = #self.temple.secrets })
  return true
end

-- D08 : les reliques de la visite ne sont acquises qu'à la réussite de l'évasion
function TempleState:commit_run_relics()
  self.visit.relics = {}
end

-- Échec (mort, compte à rebours écoulé) : les reliques de la visite retournent dans leur coffre
function TempleState:revert_run_relics()
  local back = list_to_set(self.visit.relics)
  if next(back) == nil then return 0 end
  local function filter(list, keep)
    for i = #list, 1, -1 do
      if not keep(list[i]) then table.remove(list, i) end
    end
  end
  local relics = self.temple.relics
  local chests = {}
  for r in pairs(back) do
    self.relics_taken[r] = nil
    if relics[r] and relics[r].chest then
      chests[relics[r].chest] = true
      self.chests_opened[relics[r].chest] = nil
    end
  end
  filter(self.progress.relics_taken, function(r) return not back[r] end)
  filter(self.progress.chests_opened, function(c) return not chests[c] end)
  local key = self.temple_key
  filter(self.progression.relics, function(e) return not (e.temple == key and back[e.relic]) end)
  local n = #self.visit.relics
  self.visit.relics = {}
  return n
end

-- Ligne de vue entre deux cases (Bresenham) : les cases solides intermédiaires la bloquent
function TempleState:line_of_sight(x0, y0, x1, y1)
  local map = self.map
  local dx, dy = math.abs(x1 - x0), -math.abs(y1 - y0)
  local sx = x0 < x1 and 1 or -1
  local sy = y0 < y1 and 1 or -1
  local err = dx + dy
  local x, y = x0, y0
  while true do
    if x == x1 and y == y1 then return true end
    if not (x == x0 and y == y0) and map:blocks_sight(x, y) then return false end
    local e2 = 2 * err
    if e2 >= dy then err = err + dy; x = x + sx end
    if e2 <= dx then err = err + dx; y = y + sy end
  end
end

function TempleState:exit_door_open(exit_index)
  for i, d in ipairs(self.temple.doors) do
    if d.exit == exit_index then return self.doors_open[i] == true end
  end
  return true
end

function TempleState:check_exits(cx, cy)
  local r = self.cfg.exit_sight_tiles
  for i, ex in ipairs(self.temple.exits) do
    if not self.exits_discovered[i] then
      local dx, dy = ex.tx - cx, ex.ty - cy
      -- sortie fermée par une porte : c'est la porte qu'on aperçoit
      local sx, sy = ex.tx, ex.ty
      if ex.door and not self:exit_door_open(i) then sx, sy = ex.door.tx, ex.door.ty end
      if dx * dx + dy * dy <= r * r and self:line_of_sight(cx, cy, sx, sy) then
        mark(self.progress.exits_discovered, self.exits_discovered, i)
        self:emit("exit", { exit = i, found = #self.progress.exits_discovered, total = #self.temple.exits })
      end
    end
  end
end

-- Mise à jour à chaque pas de simulation -----------------------------------------
-- x, y : centre de la boîte de collision du joueur ; hw, hh : demi-dimensions ; facing : 1..8
function TempleState:update(x, y, hw, hh, facing)
  local map, ts, w = self.map, self.map.tile_size, self.map.w
  local floor = math.floor

  -- Ramassage automatique au contact : or (la clé ancienne sort de son coffre, 04/12/2026)
  for ty = floor((y - hh) / ts), floor((y + hh - 1e-6) / ts) do
    for tx = floor((x - hw) / ts), floor((x + hw - 1e-6) / ts) do
      local i = ty * w + tx + 1
      local g = self.gold_at[i]
      if g and not self.gold_taken[g] and not self.gold_lost[g] then self:take_gold(g) end
    end
  end

  -- Dalles de pression : sous le centre du joueur
  local ci = floor(y / ts) * w + floor(x / ts) + 1
  local l = self.lock_at[ci]
  if l and self.temple.locks[l].kind == "plate" then self:pull_lever(l) end
  local pl = self.plate_at[ci]
  if pl then self:press_plate(pl, x, y, hw, hh) end

  -- Porte à clé : s'ouvre au contact si la clé est tenue (clé ancienne = progression automatique)
  -- Sans la clé : « door_bump » une fois à chaque fois que le chat vient buter contre la porte
  -- (19/12/2026 : son « bloqué »)
  local m = self.cfg.door_touch_px
  local bumping = nil
  for ty = floor((y - hh - m) / ts), floor((y + hh + m - 1e-6) / ts) do
    for tx = floor((x - hw - m) / ts), floor((x + hw + m - 1e-6) / ts) do
      local d = self.door_at[ty * w + tx + 1]
      if d and not self.doors_open[d] then
        local lock = self:lock_of_door(d)
        if lock and lock.kind == "key" and self.keys[lock.id] then
          self:open_door(d)
          self:emit("door_unlocked", { door = d, exit = lock.exit })
        elseif lock and lock.kind == "key" then
          bumping = bumping or d
        end
      end
    end
  end
  if bumping and bumping ~= self.bumped_door then
    local lock = self:lock_of_door(bumping)
    self:emit("door_bump", { door = bumping, kind = lock.exit and "exit" or "key" })
  end
  self.bumped_door = bumping

  -- Découverte des sorties : seulement quand le joueur change de case
  local cx, cy = floor(x / ts), floor(y / ts)
  if cx ~= self.last_tx or cy ~= self.last_ty then
    self.last_tx, self.last_ty = cx, cy
    self:check_exits(cx, cy)
  end

  self.target = self:find_target(x, y, facing)
end

-- Assistance de proximité : élément interactif le plus proche, de préférence devant le joueur
function TempleState:find_target(x, y, facing)
  local ts, reach = self.map.tile_size, self.cfg.reach_px
  local t = self.temple
  -- éléments propres à un niveau (pyramide : leviers, coffre, porte ; 23/12/2026), prioritaires
  if self.extra_target then
    local e = self.extra_target(x, y)
    if e then return e end
  end
  local best, best_score
  local fd = FACING_DELTA[facing or 3]
  local function consider(kind, index, tx, ty, label, actionable)
    local cx, cy = tx * ts + ts / 2, ty * ts + ts / 2
    local dx, dy = cx - x, cy - y
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist > reach then return end
    local score = dist
    if dist > 0 and (dx * fd[1] + dy * fd[2]) / dist > 0.5 then score = score - 6 end -- devant
    if not actionable then score = score + 4 end -- une info passe après une action
    if not best_score or score < best_score then
      best_score = score
      best = { kind = kind, index = index, tx = tx, ty = ty, label = label, actionable = actionable }
    end
  end
  for i, l in ipairs(t.locks) do
    if l.kind == "lever" and not self.levers[l.id] then consider("lever", i, l.tx, l.ty, "Tirer", true) end
  end
  for i, c in ipairs(t.chests) do
    if not self.chests_opened[i] then consider("chest", i, c.tx, c.ty, "Ouvrir", true) end
  end
  -- Clé ancienne qui flotte au-dessus de son coffre : prioritaire ; coffre fermé : « Ouvrir »
  for i, l in ipairs(t.locks) do
    if l.kind == "key" then
      if self:key_waiting(i) then
        local cx, cy = l.tx * ts + ts / 2, l.ty * ts + ts / 2
        if (cx - x) ^ 2 + (cy - y) ^ 2 <= (reach + 4) ^ 2 then
          return { kind = "key", index = i, tx = l.tx, ty = l.ty - 2, actionable = true, label = "Ramasser" }
        end
      elseif not self.key_chests_open[l.id] then
        consider("key_chest", i, l.tx, l.ty, "Ouvrir", true)
      end
    end
  end
  -- Fragment de carte qui flotte au-dessus de son coffre ouvert : prioritaire
  if self:fragment_waiting() then
    local c = t.chests[self.fragment_chest]
    local cx, cy = c.tx * ts + ts / 2, c.ty * ts + ts / 2
    if (cx - x) ^ 2 + (cy - y) ^ 2 <= (reach + 4) ^ 2 then
      return { kind = "fragment", tx = c.tx, ty = c.ty - 2, actionable = true, label = "Ramasser" }
    end
  end
  -- Vêtement qui flotte au-dessus de son coffre ouvert : prioritaire
  if self:garment_waiting() then
    local c = t.chests[self.garment_chest]
    local cx, cy = c.tx * ts + ts / 2, c.ty * ts + ts / 2
    if (cx - x) ^ 2 + (cy - y) ^ 2 <= (reach + 4) ^ 2 then
      return { kind = "garment", tx = c.tx, ty = c.ty - 2, actionable = true, label = "Ramasser" }
    end
  end
  -- Artefact (statue haute : on peut l'atteindre d'un peu plus loin). D13 : pas de confirmation.
  if not self.carrying and t.treasure and not t.bonus and not t.pyramid then
    local tr = t.treasure
    local cx, cy = tr.tx * ts + ts / 2, tr.ty * ts + ts / 2
    if (cx - x) ^ 2 + (cy - y) ^ 2 <= (reach + 8) ^ 2 then
      best = { kind = "artifact", tx = tr.tx, ty = tr.ty, actionable = true,
               label = self.artifact_taken and "Rejouer l'évasion" or "Prendre" }
      best_score = -100
    end
  end
  for i, d in ipairs(t.doors) do
    if not self.doors_open[i] then
      local lock = self:lock_of_door(i)
      local label = d.kind == "spikes" and "Pics" or (lock and lock.kind == "lever") and "Mécanisme"
        or d.kind == "exit" and "Sortie verrouillée" or "Verrouillée"
      consider("door", i, d.tx, d.ty, label, false)
    end
  end
  return best
end

-- Bouton d'interaction : agit sur la cible, sinon fouille les murs autour du joueur
function TempleState:interact(x, y, facing)
  local target = self.target
  if target and target.use then -- élément propre à un niveau (pyramide)
    target.use()
  elseif target and target.kind == "lever" then
    self:pull_lever(target.index)
  elseif target and target.kind == "chest" then
    self:open_chest(target.index)
  elseif target and target.kind == "key_chest" then
    self:open_key_chest(target.index)
  elseif target and target.kind == "key" then
    self:take_key(target.index)
  elseif target and target.kind == "fragment" then
    self:take_fragment()
  elseif target and target.kind == "garment" then
    self:take_garment()
  elseif target and target.kind == "artifact" then
    self:emit("artifact", { replay = self.artifact_taken })
  elseif target and target.kind == "door" then
    local lock = self:lock_of_door(target.index)
    self:emit("door_locked", { door = target.index, kind = (lock and lock.exit) and "exit" or (lock and lock.kind or "key") })
  else
    self:search(x, y, facing)
  end
  self.target = self:find_target(x, y, facing)
end

-- Fouille : révèle un mur secret devant le joueur ou sur l'une des 4 cases voisines
function TempleState:search(x, y, facing)
  local ts, w = self.map.tile_size, self.map.w
  local cx, cy = math.floor(x / ts), math.floor(y / ts)
  local fd = FACING_DELTA[facing or 3]
  local cells = { { cx + fd[1], cy + fd[2] }, { cx + 1, cy }, { cx - 1, cy }, { cx, cy + 1 }, { cx, cy - 1 } }
  for _, c in ipairs(cells) do
    local s = self.secret_at[c[2] * w + c[1] + 1]
    if s and not self.secrets_found[s] then
      self:reveal_secret(s)
      return true
    end
  end
  self:emit("nothing")
  return false
end

return TempleState
