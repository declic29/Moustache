-- src/progression/profile.lua — Partie du joueur : monde, temples persistés, progression,
-- reprise d'un run interrompu. Seul point d'accès du jeu à la sauvegarde (SAVE_SYSTEM.md).
-- Dépend du backend (LÖVE ou mémoire) : testable sans LÖVE.
local Store = require("src.save.store")
local schema = require("src.save.schema")
local migrations = require("src.save.migrations")
local temple_codec = require("src.save.temple_codec")
local world_map = require("src.world.world_map")
local generator = require("src.gen.generator")
-- Version des règles propres aux mondes (data/temple_gen.lua, worlds) : 1 donjons sans monstre,
-- 2 squelettes (17/12/2026), 3 squelettes et araignées (18/12/2026). Un temple d'un monde non terminé
-- et plus ancien est refait.
local WORLD_RULES = 3
-- Règles plus récentes pour un monde seulement (21/12/2026) : seuls ses temples pas terminés sont refaits
-- Égypte : 4 = temples de grès sans rivière (avant : règles de la jungle) ; 5 = scorpions et momies, sans
-- pièges à loup ni pics (21/12/2026)
local WORLD_RULES_BY = { egypte = 5 }

local Profile = {}
Profile.__index = Profile

function Profile.new(backend, game_version)
  local self = setmetatable({}, Profile)
  self.backend = backend
  self.store = Store.new({ backend = backend, name = "profile", dir = "save",
                           validate = schema.profile, game_version = game_version })
  self.suspend_store = Store.new({ backend = backend, name = "suspend", dir = "save",
                                   validate = schema.suspend, game_version = game_version,
                                   max_backups = 0 })
  self.data = nil
  self.temple_cache = {} -- clé → temple décodé (évite de décompresser à chaque entrée)
  return self
end

-- Charge la partie ; retourne true, info ou false, info (info.empty : aucune partie)
function Profile:load()
  local data, info = self.store:load()
  if data then
    self.data = data
    self.temple_cache = {}
    world_map.upgrade(data.world) -- parties d'avant la Mission 09 : graphe complet, brouillard
    -- fragments remis en ordre ; temple bonus d'un monde dont les 5 fragments étaient déjà là (24/12/2026)
    world_map.repair_fragments(data.progression, data.temples)
    self.hidden_on_load = {}
    for _, w in ipairs(world_map.data.worlds) do
      local id = world_map.reveal_hidden(data.world, data.progression, w)
      if id then self.hidden_on_load[#self.hidden_on_load + 1] = id end
    end
    return true, info
  end
  return false, info
end

function Profile:has_game() return self.data ~= nil end

function Profile:save()
  if not self.data then return false, "aucune partie" end
  return self.store:save(self.data)
end

function Profile:save_with_backup()
  local ok, err = self:save()
  if ok then self.store:backup() end
  return ok, err
end

-- Nouvelle partie (l'ancienne reste disponible en sauvegarde de secours)
function Profile:new_game(world_seed)
  if self.data then self.store:backup() end
  self.data = {
    format = migrations.CURRENT,
    world = world_map.new_world(world_seed),
    temples = {},
    progression = { gold_total = 0, relics = {}, stats = { runs = 0, escapes = 0, deaths = 0 },
                    lives = {}, badges_lost = {} },
    meta = { created = self.backend.time(), play_time = 0 },
  }
  self.temple_cache = {}
  self:invalidate_suspend()
  return self:save_with_backup()
end

function Profile:find_temple_entry(key)
  for _, t in ipairs(self.data.temples) do
    if t.key == key then return t end
  end
  return nil
end

-- Temple d'un nœud : généré à la première visite, puis TOUJOURS relu depuis la sauvegarde.
function Profile:temple_for_node(node_id)
  local node = world_map.find_node(self.data.world, node_id)
  if not node then return nil, "nœud inconnu" end
  local key = node.temple_key or node_id
  if self.temple_cache[key] then return self.temple_cache[key], self:find_temple_entry(key) end

  local entry = self:find_temple_entry(key)
  local def, wdef = world_map.node_def(node_id)
  local bonus = def and def.bonus or nil
  -- monde du temple : ses réglages (data/temple_gen.lua, worlds). La jungle garde ceux d'origine.
  local world_id = wdef and wdef.id ~= "jungle" and wdef.id or nil
  local rules = world_id and (WORLD_RULES_BY[world_id] or WORLD_RULES)
  if entry and world_id and (entry.world_rules or 0) < rules and not entry.progress.artifact_taken
     and node.state ~= "closed" then
    -- temple d'un monde généré avec des règles plus anciennes (jungle avant le 17/12/2026, donjon sans
    -- squelette…), pas terminé : refait
    for i, t in ipairs(self.data.temples) do
      if t == entry then table.remove(self.data.temples, i) break end
    end
    entry = nil
  end
  local stale = entry and bonus and (not (entry.structure and entry.structure.bonus)
    or (entry.bonus_version or 1) < generator.BONUS_VERSION)
  if stale and not entry.progress.artifact_taken and node.state ~= "closed" then
    -- temple caché généré avant qu'il devienne un labyrinthe bonus (16/12/2026), ou labyrinthe bonus
    -- d'un ancien réglage (60 s, plus petit ; 17/12/2026) jamais terminé : on le refait
    for i, t in ipairs(self.data.temples) do
      if t == entry then table.remove(self.data.temples, i) break end
    end
    entry = nil
  end
  if not entry then
    local seed = world_map.temple_seed(self.data.world.world_seed, node_id)
    local opts = (bonus or world_id) and { bonus = bonus, world = world_id } or nil
    local t
    if def and def.pyramid then -- intérieur de la pyramide : plan fixe (src/gen/pyramid.lua, 23/12/2026)
      t = require("src.gen.pyramid").build(seed)
    else
      t = generator.generate(seed, node.difficulty or 1, opts)
    end
    if not t then return nil, "génération impossible" end
    entry = {
      key = key,
      structure = temple_codec.encode(t, self.backend),
      explored = temple_codec.encode_mask({}, t.size, self.backend),
      progress = { exits_discovered = {}, secrets_found = {}, chests_opened = {},
                   relics_taken = {}, artifact_taken = false },
      bonus_version = bonus and generator.BONUS_VERSION or nil,
      world_rules = rules or nil, -- généré avec les règles de son monde
    }
    self.data.temples[#self.data.temples + 1] = entry
    self:save()
  end
  local temple, err = temple_codec.decode(entry.structure, self.backend)
  if not temple then return nil, err end
  self.temple_cache[key] = temple
  return temple, entry
end

function Profile:explored_mask(entry, size)
  return temple_codec.decode_mask(entry.explored, size, self.backend)
end

function Profile:store_explored(entry, mask, size)
  entry.explored = temple_codec.encode_mask(mask, size, self.backend)
end

-- Carte du monde (Mission 09) ---------------------------------------------------------

-- Retour sur la carte depuis le temple du nœud (sortie empruntée, idole rapportée) : révèle les
-- temples, le temple caché, le badge et les tenues ; sauvegarde. Retourne ce qui a changé.
function Profile:leave_temple(node_id, info)
  local out = world_map.leave_temple(self.data.world, self.data.progression, node_id, info)
  self:save()
  return out
end

-- Voyage libre (D12) : le chat se place sur un temple visible
function Profile:travel(node_id)
  local node = world_map.find_node(self.data.world, node_id)
  if not node or node.state == "hidden" then return false end
  self.data.world.current_node = node_id
  self:save()
  return true
end

-- Les 9 vies (décision D28) ------------------------------------------------------
-- Vies par monde (biome). Les parties créées avant la Mission 07 démarrent à 9 vies.

function Profile:lives(world, max)
  local prog = self.data.progression
  prog.lives = prog.lives or {}
  if prog.lives[world] == nil then prog.lives[world] = max end
  return prog.lives[world]
end

-- Une vie perdue. Retourne le nombre de vies restantes ; à 0, les vies remontent au maximum,
-- le badge « 9 vies » du monde est perdu, et la fonction retourne 0.
function Profile:lose_life(world, max)
  local prog = self.data.progression
  local left = self:lives(world, max) - 1
  prog.badges_lost = prog.badges_lost or {}
  prog.badges_lost[world] = true
  prog.stats = prog.stats or {}
  prog.stats.deaths = (prog.stats.deaths or 0) + 1
  if left <= 0 then
    prog.lives[world] = max
    return 0
  end
  prog.lives[world] = left
  return left
end

function Profile:badge_intact(world)
  local lost = self.data.progression.badges_lost
  return not (lost and lost[world])
end

-- Reprise d'un run interrompu (SAVE_SYSTEM.md §6) ---------------------------------

function Profile:write_suspend(snapshot)
  snapshot.format = 1
  snapshot.consumed = false
  snapshot.time = self.backend.time()
  return self.suspend_store:save(snapshot)
end

function Profile:invalidate_suspend()
  self.suspend_store:load()
  return self.suspend_store:save({ format = 1, consumed = true })
end

-- Instantané valide et non consommé, sinon nil
function Profile:pending_suspend()
  local data = self.suspend_store:load()
  if data and not data.consumed and self.data and self:find_temple_entry(data.temple_key) then
    return data
  end
  return nil
end

-- Usage unique : l'instantané est marqué consommé dès la reprise
function Profile:consume_suspend()
  local data = self:pending_suspend()
  if data then self:invalidate_suspend() end
  return data
end

return Profile
